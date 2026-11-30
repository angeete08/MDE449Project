import from planning_rules { generate_week, meal_catalog }
import from exercise_resources { exercise_resource }

test "all generated movements have specific instructions" {
    names: set[str] = set();
    for equipment in ["bodyweight", "dumbbells", "gym"] {
        for day in generate_week({"goal": "muscle", "experience": "beginner", "days": 7, "equipment": equipment, "diet": "vegetarian", "calories": 2000}) {
            for e in day["exercises"] {
                names.add(e["name"]);
                assert exercise_resource(e["name"]).startswith("https://");
                assert "search" not in exercise_resource(e["name"]);
            }
        }
    }
    assert len(names) == 22;
    assert exercise_resource("Unknown movement") == "";
}

test "sample week includes workouts rest and meal portions" {
    week = generate_week({"goal": "active", "experience": "beginner", "days": 3, "equipment": "bodyweight", "diet": "vegetarian", "calories": 2000});
    assert len(week) == 7;
    assert len([d for d in week if not d["rest"]]) == 3;
    assert len([d for d in week if d["rest"]]) == 4;
    assert len(meal_catalog("vegetarian")[:3]) == 3;
}
