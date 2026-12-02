import copy;
import tempfile;
import from datetime { date, timedelta }
import from jaclang.testing.testing { JacTestClient }
import from planner { make_state, validate_state, update_feedback, current_week_state, swap_exercise, move_workout, skip_workout }
import from planning_rules { generate_week }
import from plan_changes { EXERCISE_GROUPS, swap_options, is_skipped }
import from workout_rules { change_completion, completed_indices }
import from exercise_resources { exercise_resource }

glob MONDAY = "2026-10-19";

def edit_profile() -> dict[str, any] {
    return {"goal": "muscle", "days": 3, "equipment": "dumbbells", "diet": "vegetarian", "experience": "beginner", "calories": 2000};
}

def refused(action: Callable[[], any]) -> bool {
    try { action(); return False; } except ValueError { return True; }
}

test "every strength exercise has an equipment-free alternative with instructions" {
    for equipment in ["bodyweight", "dumbbells", "gym"] {
        for day in generate_week({**edit_profile(), "equipment": equipment, "days": 2}) {
            names = [e["name"] for e in day["exercises"]];
            for e in day["exercises"] {
                options = swap_options(e["name"], []);
                assert options and e["name"] not in options;
                assert any([name in generate_names("bodyweight") for name in options]), e["name"];
                for name in options { assert exercise_resource(name); assert e["name"] in swap_options(name, []); }
                assert not any([name in names for name in swap_options(e["name"], names)]);
            }
        }
    }
    assert swap_options("Gentle mobility", []) == [];
}

def generate_names(equipment: str) -> list[str] {
    return [e["name"] for day in generate_week({**edit_profile(), "equipment": equipment, "days": 2}) for e in day["exercises"]];
}

test "swap keeps amounts and survives validation and difficulty changes" {
    state = make_state(edit_profile(), MONDAY);
    before = copy.deepcopy(state);
    later = swap_exercise(state, 4, 0, "Chair squat", MONDAY);
    assert state == before;
    assert later["plan"][4]["exercises"][0]["name"] == "Chair squat";
    assert later["plan"][4]["exercises"][0]["reps"] == before["plan"][4]["exercises"][0]["reps"];
    assert validate_state(later) == later;
    rated = update_feedback(later, 0, "easy");
    assert rated["plan"][4]["exercises"][0] == {"name": "Chair squat", "sets": 2, "reps": 11};
    assert validate_state(rated) == rated;
    original = before["plan"][4]["exercises"][0]["name"];
    assert "changes" not in swap_exercise(later, 4, 0, original, MONDAY);
    assert refused(lambda -> any { return swap_exercise(state, 4, 0, "Lat pulldown", MONDAY); });
    assert refused(lambda -> any { return swap_exercise(state, 4, 0, "Invented move", MONDAY); });
    assert refused(lambda -> any { return swap_exercise(state, 0, 0, "Chair squat", "2026-10-20"); });
}

test "missed workout moves to a later rest day with its swaps and back" {
    swapped = swap_exercise(make_state(edit_profile(), MONDAY), 0, 0, "Chair squat", MONDAY);
    moved = move_workout(swapped, 0, 1, "2026-10-20");
    assert moved["plan"][0]["rest"] and moved["plan"][0]["date"] == MONDAY;
    assert moved["plan"][1]["day"] == "Tuesday" and moved["plan"][1]["date"] == "2026-10-20";
    assert moved["plan"][1]["exercises"] == swapped["plan"][0]["exercises"];
    assert validate_state(moved) == moved;
    again = move_workout(moved, 1, 3, "2026-10-20");
    assert again["plan"][3]["exercises"] == swapped["plan"][0]["exercises"];
    assert update_feedback(again, 2, "hard")["plan"][3]["exercises"][0] == {"name": "Chair squat", "sets": 2, "reps": 9};
    assert refused(lambda -> any { return move_workout(swapped, 0, 2, MONDAY); });
    assert refused(lambda -> any { return move_workout(swapped, 2, 1, "2026-10-21"); });
    assert refused(lambda -> any { return move_workout(swapped, 1, 3, MONDAY); });
    full = make_state({**edit_profile(), "days": 7}, MONDAY);
    for target in range(7) { assert refused(lambda -> any { return move_workout(full, 0, target, MONDAY); }); }
}

test "moves keep exact amounts saved before a difficulty change" {
    rated = update_feedback(make_state({**edit_profile(), "days": 4}, MONDAY), 1, "easy");
    assert rated["plan"][0]["exercises"][0]["reps"] == 10 and rated["plan"][3]["exercises"][0]["reps"] == 11;
    moved = move_workout(rated, 0, 2, "2026-10-21");
    assert moved["plan"][2]["exercises"] == rated["plan"][0]["exercises"];
    assert moved["plan"][3] == rated["plan"][3] and moved["plan"][1] == rated["plan"][1];
    assert moved["feedback"] == rated["feedback"];
}

test "completed and rated work cannot be swapped moved or skipped" {
    state = make_state(edit_profile(), MONDAY);
    started = change_completion(state, 0, 1, True, MONDAY);
    assert refused(lambda -> any { return swap_exercise(started, 0, 1, "Wall push-up", MONDAY); });
    assert refused(lambda -> any { return move_workout(started, 0, 1, MONDAY); });
    assert refused(lambda -> any { return skip_workout(started, 0, True); });
    partial = swap_exercise(started, 0, 0, "Chair squat", MONDAY);
    assert completed_indices(partial, partial["plan"][0]) == [1];
    assert partial["plan"][0]["exercises"][1] == state["plan"][0]["exercises"][1];
    rated = update_feedback(state, 0, "right");
    assert refused(lambda -> any { return swap_exercise(rated, 0, 0, "Chair squat", MONDAY); });
    assert refused(lambda -> any { return move_workout(rated, 0, 1, MONDAY); });
    assert refused(lambda -> any { return skip_workout(rated, 0, True); });
    # Legacy weeks imply completion from a rating; editing another day must retain it.
    edited = move_workout(rated, 2, 3, MONDAY);
    assert completed_indices(edited, edited["plan"][0]) == [0, 1, 2, 3];
}

test "skips can be undone and block logging" {
    state = make_state(edit_profile(), MONDAY);
    skipped = skip_workout(state, 0, True);
    assert is_skipped(skipped, 0) and validate_state(skipped) == skipped;
    assert refused(lambda -> any { return change_completion(skipped, 0, 0, True, MONDAY); });
    assert refused(lambda -> any { return update_feedback(skipped, 0, "easy"); });
    assert "changes" not in skip_workout(skipped, 0, False);
    assert not is_skipped(move_workout(skipped, 0, 1, MONDAY), 1);
    assert refused(lambda -> any { return skip_workout(state, 1, True); });
}

test "changes stay in their own week and damaged values are refused" {
    edited = move_workout(swap_exercise(make_state(edit_profile(), MONDAY), 0, 0, "Chair squat", MONDAY), 0, 1, MONDAY);
    following = current_week_state(edit_profile(), edited, "2026-10-27");
    assert "changes" not in following and not following["plan"][0]["rest"];
    assert following["history"][0]["plan"] == edited["plan"];
    assert validate_state(following) == following;
    for broken in [[], {"slots": [0, 0, 1, 2, 3, 4, 5]}, {"slots": [True, 0, 2, 3, 4, 5, 6]}, {"swaps": {"0": {"0": "Invented move"}}},
        {"swaps": {"0": {"9": "Chair squat"}}}, {"skipped": [1]}, {"skipped": [0, 0]}, {"extra": 1}] {
        state = make_state(edit_profile(), MONDAY);
        state["changes"] = broken;
        assert refused(lambda -> any { return validate_state(state); }), str(broken);
    }
    # A plan that disagrees with its stored changes is refused too.
    mismatch = make_state(edit_profile(), MONDAY);
    mismatch["changes"] = {"swaps": {"0": {"0": "Chair squat"}}};
    assert refused(lambda -> any { return validate_state(mismatch); });
}

test "plan edit API requires sign-in and saves validated edits" {
    with tempfile.TemporaryDirectory() as storage {
        client = JacTestClient.from_file("main.jac", base_path=storage);
        try {
            today = date.today();
            monday = (today - timedelta(days=today.weekday())).isoformat();
            stamp = today.isoformat();
            for (path, extra) in [("swap_plan_exercise", {"exercise": 0, "name": "Chair squat"}), ("move_plan_workout", {"target": 6}), ("skip_plan_workout", {"skipped": True})] {
                denied = client.post("/function/" + path, json={"week_id": "x", "day": 0, "today": stamp, **extra});
                assert denied.status_code == 401, path + " " + str(denied.status_code);
            }
            client.register_user("edit-alice", "edit-test-password");
            client.login("edit-alice", "edit-test-password");
            client.post("/function/save_profile", json={"name": "Alice", "goal": "gain_muscle", "level": "beginner",
                "days_per_week": 6, "equipment": ["dumbbells"], "diet": "none", "calorie_target": 2000,
                "health_conditions": "", "store_data": True, "wearables": [], "local_date": monday});
            state = client.post("/function/get_plan_state", json={}).json()["data"]["result"];
            week = state["week_id"];
            # Six-day weeks leave Sunday open, so this works on any weekday before Sunday's own edits.
            moved = client.post("/function/move_plan_workout", json={"week_id": week, "day": 0, "target": 6, "today": stamp}).json();
            assert moved["ok"], str(moved);
            swapped = client.post("/function/swap_plan_exercise", json={"week_id": week, "day": 6, "exercise": 0, "name": "Chair squat", "today": stamp}).json();
            assert swapped["ok"], str(swapped);
            skipped = client.post("/function/skip_plan_workout", json={"week_id": week, "day": 6, "skipped": True, "today": stamp}).json();
            assert skipped["ok"], str(skipped);
            days = client.post("/function/get_plan", json={}).json()["data"]["result"];
            assert days[0]["is_rest"] and days[6]["skipped"] and days[6]["exercises"][0]["name"] == "Chair squat";
            assert not client.post("/function/skip_plan_workout", json={"week_id": "other", "day": 6, "skipped": False, "today": stamp}).json()["ok"];
            assert not client.post("/function/move_plan_workout", json={"week_id": week, "day": 1, "target": 2, "today": stamp}).json()["ok"];
            assert not client.post("/function/move_plan_workout", json={"week_id": week, "day": 1, "target": 0, "today": "2020-01-01"}).json()["ok"];
            # Offline replay accepts the edited week as its base and value.
            snap = client.post("/function/offline_snapshot", json={}).json()["data"]["result"];
            replay = client.post("/function/sync_offline_change", json={"owner": snap["owner"], "change": {"kind": "plan", "key": "plan", "base": snap["state"], "value": snap["state"]}}).json();
            assert replay["data"]["result"]["status"] == "already_applied", str(replay);
        } finally { client.close(); }
    }
}
