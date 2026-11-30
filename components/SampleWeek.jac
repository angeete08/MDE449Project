import from "@jac/runtime" { Link }
import from ..planning_rules { generate_week, meal_catalog }
import from .ProfileUse { ProfileUse }
import from .ExerciseTutorial { ExerciseTutorial }

def:pub SampleWeek() -> JsxElement {
    profile = {"goal": "active", "experience": "beginner", "days": 3, "equipment": "bodyweight", "diet": "vegetarian", "calories": 2000};
    week = generate_week(profile);
    return <main className="mx-auto flex max-w-5xl flex-col gap-6 p-6">
        <Link to="/">← Stride home</Link>
        <h1 className="text-3xl font-semibold">Explore a sample week</h1>
        <p>Example only · Beginner · Stay active · Three workouts · Bodyweight · Vegetarian. No account needed. This preview does not save any data.</p>
        <p>Workouts use Stride's planning rules, not an AI-generated prescription. The 2,000 kcal example target is illustrative, not a recommendation.</p>
        <ProfileUse/>
        <div className="grid gap-4 md:grid-cols-2">{for day in week {
            <article key={day["day"]} className="rounded-xl border bg-card p-5">
                <h2 className="text-xl font-semibold">{day["day"] + " · " + day["title"]}</h2>
                <p>{day["note"]}</p>
                {for e in day["exercises"] {
                    <div key={e["name"]} className="my-3"><strong>{e["name"]}</strong><p>{str(e["duration"]) + " min" if e.get("duration") else str(e["sets"]) + " × " + str(e["reps"])}</p><ExerciseTutorial name={e["name"]}/></div>
                }}
            </article>
        }}</div>
        <h2 className="text-2xl font-semibold">Sample meal ideas</h2>
        <p>Approximate calories per serving. These examples are not a complete daily menu.</p>
        {for meal in meal_catalog("vegetarian")[:3] { <article key={meal["name"]}><h3>{meal["name"]}</h3><p>{meal["detail"] + " ≈ " + str(meal["calories"]) + " kcal per serving"}</p></article> }}
        <Link className="font-semibold underline" to="/onboarding">Build my plan →</Link>
    </main>;
}
