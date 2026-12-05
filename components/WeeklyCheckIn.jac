import from ..weekly_checkin { week_summary, checkin_note }
import from .offline_planner { shift_day }

# Shown on Today while this week is open. Answers can change until the week ends.
def:pub WeeklyCheckIn(state: dict[str, any], today: str, busy: bool,
    onAnswer: Callable[[str], None]) -> JsxElement {
    if not state.get("plan") or not (state["start_date"] <= today <= state["end_date"]) { return <span hidden={True}/>; }
    s = week_summary(state);
    answer = state.get("checkin", {}).get("answer", "");
    choices = [["working", "Yes, it's working"], ["too_hard", "It's too much"], ["too_easy", "It's too easy"]];
    following = shift_day(str(state["end_date"]), 1);
    # A week that is already saved is never regenerated, so the answer cannot change it.
    saved_next = len([w for w in state.get("upcoming", []) if w["start_date"] == following]) > 0;
    note = ("Next week is already saved, so it stays as it is. Your answer is kept with this week's history." if saved_next else checkin_note(state));
    rated = s["easy"] + s["right"] + s["hard"];
    return <section className="weekly-checkin" aria-label="Weekly check-in">
        <h2>Weekly check-in</h2>
        <p className="checkin-summary">{str(s["done"]) + " of " + str(s["planned"]) + " workouts done this week"
            + (" · " + str(s["started"]) + " started" if s["started"] else "")
            + (" · " + str(s["skipped"]) + " skipped" if s["skipped"] else "")}</p>
        <p className="checkin-ratings">{"Your ratings: " + str(s["easy"]) + " too easy · " + str(s["right"]) + " just right · " + str(s["hard"]) + " too hard" if rated else "No workouts rated yet this week."}</p>
        <fieldset>
            <legend>Is this plan working for you?</legend>
            <div className="checkin-choices">{for c in choices {
                <button key={c[0]} aria-pressed={answer == c[0]} disabled={busy} onClick={lambda { onAnswer(c[0]); }}>{c[1]}</button>
            }}</div>
        </fieldset>
        {answer and <p role="status">{"Saved. " + note + " You can change your answer until Sunday."}</p>}
        <p className="checkin-fine-print">Workouts already in this week stay as they are. Your answer is a preference, not a fitness or health assessment.</p>
    </section>;
}
