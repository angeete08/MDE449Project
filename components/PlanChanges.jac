import from ..plan_changes { exercise_gear, swap_options }
import from ..services.stride { PlanDay }

# This-week edits for one unrated workout. Completed exercises are never offered.
def:pub PlanChanges(day: PlanDay, plan: list[PlanDay], today: str, busy: bool,
    onSwap: Callable[[int, int, str], None], onMove: Callable[[int, int], None],
    onSkip: Callable[[int, bool], None]) -> JsxElement {
    if day.is_rest or day.feedback { return <span hidden={True}/>; }
    if day.skipped {
        return <div className="plan-changes"><p>Skipped this week.</p>
            <button disabled={busy} onClick={lambda { onSkip(day.order, False); }}>{"Undo skip for " + day.day}</button></div>;
    }
    names = [str(e["name"]) for e in day.exercises];
    open_days = [d for d in plan if d.is_rest and d.date >= today];
    started = len(day.completed) > 0;
    swappable: list[int] = [i for (i, name) in enumerate(names) if day.date >= today and i not in day.completed and len(swap_options(name, names)) > 0];
    if started and len(swappable) == 0 { return <span hidden={True}/>; }
    return <details className="plan-changes"><summary>{"Change " + day.day + "'s workout"}</summary>
        <p>Changes apply to this week only. Sets and reps stay the same.</p>
        {for i in swappable {
            <label key={names[i]}>{"Swap " + names[i]}
                <select aria-label={"Swap " + names[i] + " on " + day.day} disabled={busy} value="" onChange={lambda (event: any) { if event.target.value { onSwap(day.order, i, event.target.value); } }}>
                    <option value="">Keep this exercise</option>
                    {for name in swap_options(names[i], names) { <option key={name} value={name}>{name + " · " + exercise_gear(name)}</option> }}
                </select>
            </label>
        }}
        {if started {
            <p>You have started this workout, so it stays on this day.</p>
        } else {
            if len(open_days) > 0 {
                <label>Move to a rest day
                    <select aria-label={"Move " + day.day + " workout"} disabled={busy} value="" onChange={lambda (event: any) { if event.target.value { onMove(day.order, int(event.target.value)); } }}>
                        <option value="">{"Keep on " + day.day}</option>
                        {for d in open_days { <option key={d.date} value={str(d.order)}>{d.day + " · " + d.date}</option> }}
                    </select>
                </label>
            } else {
                <p>No rest days are left this week to move it to.</p>
            }
            <button disabled={busy} onClick={lambda { onSkip(day.order, True); }}>{"Skip " + day.day + "'s workout"}</button>
        }}
    </details>;
}

# Earlier workouts this week with nothing checked, rated or skipped.
def:pub MissedWorkouts(plan: list[PlanDay], today: str, busy: bool,
    onMove: Callable[[int, int], None], onSkip: Callable[[int, bool], None]) -> JsxElement {
    missed = [d for d in plan if d.date < today and not d.is_rest and not d.feedback and not d.skipped and len(d.completed) == 0];
    this_week = len([d for d in plan if d.date == today]) > 0;
    open_days = [d for d in plan if d.is_rest and d.date >= today];
    if not this_week or len(missed) == 0 { return <span hidden={True}/>; }
    return <section className="plan-changes missed-workouts" aria-label="Missed workouts">
        <h2>Catch up at your pace</h2>
        {for d in missed {
            <div key={d.date}><p>{d.day + "'s " + d.title + " isn't marked done. Move it, skip it, or check it off in Plan if you did it."}</p>
                {if len(open_days) > 0 {
                    <select aria-label={"Move missed " + d.day + " workout"} disabled={busy} value="" onChange={lambda (event: any) { if event.target.value { onMove(d.order, int(event.target.value)); } }}>
                        <option value="">Move to…</option>
                        {for o in open_days { <option key={o.date} value={str(o.order)}>{o.day + (" (today)" if o.date == today else "")}</option> }}
                    </select>
                } else { <p>No rest days are left this week.</p> }}
                <button disabled={busy} onClick={lambda { onSkip(d.order, True); }}>{"Skip missed " + d.day + " workout"}</button>
            </div>
        }}
    </section>;
}
