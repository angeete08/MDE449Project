import copy;
import tempfile;
import from datetime { date, timedelta }
import from jaclang.testing.testing { JacTestClient }
import from planner { make_state, validate_state, update_feedback, current_week_state, preview_week_state, create_plan, skip_workout, save_checkin }
import from workout_rules { change_completion }
import from weekly_checkin { week_summary, next_offsets, checkin_note }

glob MONDAY = "2026-10-19";

def checkin_profile() -> dict[str, any] {
    return {"goal": "muscle", "days": 3, "equipment": "bodyweight", "diet": "vegetarian", "experience": "beginner", "calories": 2000};
}

def refused(action: Callable[[], any]) -> bool {
    try { action(); return False; } except ValueError { return True; }
}

test "summary counts done started skipped and ratings" {
    state = make_state(checkin_profile(), MONDAY);
    assert week_summary(state) == {"planned": 3, "done": 0, "started": 0, "skipped": 0, "easy": 0, "right": 0, "hard": 0};
    state = update_feedback(state, 0, "hard");
    for e in range(4) { state = change_completion(state, 2, e, True, "2026-10-21"); }
    state = skip_workout(state, 4, True);
    assert week_summary(state) == {"planned": 3, "done": 2, "started": 0, "skipped": 1, "easy": 0, "right": 0, "hard": 1};
    started = change_completion(make_state(checkin_profile(), MONDAY), 0, 1, True, MONDAY);
    assert week_summary(started)["started"] == 1 and week_summary(started)["done"] == 0;
}

test "answers shape only the next week and leave this week unchanged" {
    state = update_feedback(make_state(checkin_profile(), MONDAY), 0, "right");
    for (answer, step) in [("working", 0), ("too_hard", -1), ("too_easy", 1)] {
        saved = save_checkin(state, answer, "2026-10-23");
        assert saved["plan"] == state["plan"] and saved["offsets"] == state["offsets"];
        assert validate_state(saved) == saved;
        assert next_offsets(saved) == {"strength": step, "cardio": step};
        assert checkin_note(saved);
        following = current_week_state(checkin_profile(), saved, "2026-10-27");
        assert following["offsets"] == {"strength": step, "cardio": step} and "checkin" not in following;
        assert following["plan"][0]["exercises"][0]["reps"] == 10 + step;
        assert following["history"][0]["checkin"]["answer"] == answer;
        assert preview_week_state(checkin_profile(), saved, "2026-10-23")["offsets"] == {"strength": step, "cardio": step};
        assert create_plan(checkin_profile(), saved)["state"]["offsets"] == {"strength": step, "cardio": step};
        assert validate_state(following) == following;
    }
    # The latest answer wins, and limits still apply.
    changed = save_checkin(save_checkin(state, "too_hard", "2026-10-20"), "working", "2026-10-21");
    assert changed["checkin"] == {"answer": "working", "date": "2026-10-21"};
    hardest = copy.deepcopy(state);
    hardest["offsets"] = {"strength": 4, "cardio": 4};
    assert next_offsets(save_checkin(hardest, "too_easy", MONDAY)) == {"strength": 4, "cardio": 4};
    assert "hardest" in checkin_note(save_checkin(hardest, "too_easy", MONDAY));
    # A week opened again keeps its own answer.
    again = save_checkin(state, "too_easy", MONDAY);
    assert current_week_state(checkin_profile(), again, "2026-10-22") == again;
}

test "bad check-ins are refused" {
    state = make_state(checkin_profile(), MONDAY);
    assert refused(lambda -> any { return save_checkin(state, "maybe", MONDAY); });
    assert refused(lambda -> any { return save_checkin(state, "working", "2026-10-26"); });
    assert refused(lambda -> any { return save_checkin(state, "working", "2026-10-18"); });
    for broken in [[], {"answer": "working"}, {"answer": "nope", "date": MONDAY}, {"answer": "working", "date": "2026-10-30"},
        {"answer": "working", "date": MONDAY, "note": "x"}, {"answer": "working", "date": 5}] {
        bad = copy.deepcopy(state);
        bad["checkin"] = broken;
        assert refused(lambda -> any { return validate_state(bad); }), str(broken);
    }
}

test "check-in API requires sign-in and saves this week's answer" {
    with tempfile.TemporaryDirectory() as storage {
        client = JacTestClient.from_file("main.jac", base_path=storage);
        try {
            today = date.today();
            stamp = today.isoformat();
            denied = client.post("/function/save_weekly_checkin", json={"week_id": "x", "answer": "working", "today": stamp});
            assert denied.status_code == 401;
            client.register_user("checkin-alice", "checkin-test-password");
            client.login("checkin-alice", "checkin-test-password");
            client.post("/function/save_profile", json={"name": "Alice", "goal": "gain_muscle", "level": "beginner",
                "days_per_week": 3, "equipment": ["none"], "diet": "none", "calorie_target": 2000,
                "health_conditions": "", "store_data": True, "wearables": [], "local_date": stamp});
            week = client.post("/function/get_plan_state", json={}).json()["data"]["result"]["week_id"];
            saved = client.post("/function/save_weekly_checkin", json={"week_id": week, "answer": "too_hard", "today": stamp}).json();
            assert saved["ok"], str(saved);
            assert saved["data"]["result"]["checkin"]["answer"] == "too_hard";
            state = client.post("/function/get_plan_state", json={}).json()["data"]["result"];
            assert state["checkin"] == {"answer": "too_hard", "date": stamp};
            preview = client.post("/function/preview_next_week", json={"today": stamp}).json()["data"]["result"];
            assert preview["offsets"] == {"strength": -1, "cardio": -1};
            assert not client.post("/function/save_weekly_checkin", json={"week_id": week, "answer": "bad", "today": stamp}).json()["ok"];
            assert not client.post("/function/save_weekly_checkin", json={"week_id": "other", "answer": "working", "today": stamp}).json()["ok"];
            assert not client.post("/function/save_weekly_checkin", json={"week_id": week, "answer": "working", "today": "2020-01-06"}).json()["ok"];
            # Offline replay accepts a week carrying a check-in.
            snap = client.post("/function/offline_snapshot", json={}).json()["data"]["result"];
            replay = client.post("/function/sync_offline_change", json={"owner": snap["owner"], "change": {"kind": "plan", "key": "plan", "base": snap["state"], "value": snap["state"]}}).json();
            assert replay["data"]["result"]["status"] == "already_applied", str(replay);
        } finally { client.close(); }
    }
}
