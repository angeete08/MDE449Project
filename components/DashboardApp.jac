import from .offline_store { clear_for_logout, erase_offline, read_offline }
import from "@jac/runtime" { Link, useNavigate, jacLogout }
import from "@hugeicons/react" { HugeiconsIcon }
import from "@hugeicons/core-free-icons" {
    PlusSignIcon,
    Settings01Icon,
    Logout01Icon
}
import from .ui.button { Button }
import from .ui.card { Card, CardHeader, CardTitle, CardDescription, CardContent }
import from .ui.input { Input }
import from .ui.field { Field, FieldLabel }
import from .ui.badge { Badge }
import from .ui.tabs { Tabs, TabsList, TabsTrigger, TabsContent }
import from .ui.dialog {
    Dialog,
    DialogTrigger,
    DialogContent,
    DialogHeader,
    DialogTitle,
    DialogFooter
}
import from .ui.progress { Progress }
import from .BrandMark { BrandMark }
import from ..services.stride {
    Profile,
    PlanDay,
    DailyLog,
    get_profile,
    get_plan,
    get_logs,
    give_feedback,
    save_log,
    meal_plan,
    regenerate_plan,
    preview_next_week,
    get_plan_state,
    set_weekly_goal,
    get_activity_summary,
    get_movement_break,
    clear_account_data
}
import from .Nutrition { Nutrition }
import from .ChatCoach { ChatCoach }
import from .ChatHistory { ChatHistory }
import from .WorkoutChecklist { WorkoutChecklist }
import from .ProgressCalendar { ProgressCalendar }
import from .PlanChanges { PlanChanges, MissedWorkouts }
import from .WeeklyCheckIn { WeeklyCheckIn }
import from .Walkthrough { Walkthrough }
import from .EnergyBalance { EnergyBalance }
import from ..workout_rules { day_energy }
import from ..services.stride { set_exercise_completed, swap_plan_exercise, move_plan_workout, skip_plan_workout, save_weekly_checkin }
import from ..pdf_export { download_plan_pdf }

# All date comparisons and week totals use this browser-local calendar date.
def local_today() -> str {
    d = new(Date);
    mm = str(d.getMonth() + 1);
    dd = str(d.getDate());
    if len(mm) < 2 {
        mm = "0" + mm;
    }
    if len(dd) < 2 {
        dd = "0" + dd;
    }
    return str(d.getFullYear()) + "-" + mm + "-" + dd;
}

def:pub DashboardApp(mobile: bool = False) -> JsxElement {
    has profile: Profile | None = None;
    has plan: list[PlanDay] = [],
        logs: list[DailyLog] = [];
    has meals: list[dict[str, any]] = [];
    has activity: dict[str, any] = {},
        plan_state: dict[str, any] = {},
        snack: dict[str, any] = {};
    has loading: bool = True,
        busy: bool = False,
        log_open: bool = False;
    has show_tour: bool = False;
    has tab: str = "today",
        message: str = "",
        goal: str = "150",
        sitting: str = "60";
    has week_preview: dict[str, any] = {},
        preview_open: bool = False;
    has log_date: str = "",
        log_steps: str = "0",
        log_extra: str = "0",
        log_calories: str = "0",
        log_miles: str = "0",
        log_minutes: str = "0";
    nav = useNavigate();

    def logged_energy(stamp: str) -> int {
        return day_energy(plan_state, stamp, [{"date": row.date, "calories_burned": row.calories_burned} for row in logs])["logged"];
    }

    def navigate_tour(destination: str) {
        if destination in ["today", "plan", "meals", "coach", "history"] { tab = destination; }
    }

    async def refresh() {
        profile = await get_profile();
        if profile is not None {
            results: any = await Promise.all([
                get_plan(),
                get_logs(),
                get_plan_state(),
                get_activity_summary(local_today()),
                meal_plan()
            ]);
            plan = results[0];
            logs = results[1];
            plan_state = results[2];
            activity = results[3];
            meals = results[4];
            goal = str(profile.weekly_minutes_goal);
        }
    }

    async can with entry {
        try {
            await refresh();
            if profile is not None { show_tour = not profile.walkthrough_seen; }
        } except Exception {
            message = "Could not load your account. Reload or sign in again.";
            try { if read_offline() { nav("/offline"); } } except Exception { }
        } finally {
            loading = False;
            log_date = local_today();
        }
    }

    async def toggle_exercise(day: int, exercise: int, checked: bool) {
        if busy { return; }
        busy = True;
        try {
            plan = await set_exercise_completed(str(plan_state["week_id"]), day, exercise, checked, local_today());
            plan_state = await get_plan_state();
            message = "Exercise completion saved. Estimated calories updated.";
        } except Exception { message = "Could not save completion. Reload if your workout week changed."; }
        finally { busy = False; }
    }

    async def after_plan_edit(days: list[PlanDay], note: str) {
        plan = days;
        plan_state = await get_plan_state();
        message = note;
    }

    async def swap_one(day: int, exercise: int, name: str) {
        if busy { return; }
        busy = True;
        try { await after_plan_edit(await swap_plan_exercise(str(plan_state["week_id"]), day, exercise, name, local_today()), "Exercise swapped for this week."); }
        except Exception { message = "Could not swap that exercise. Reload if your workout week changed."; }
        finally { busy = False; }
    }

    async def move_one(day: int, target: int) {
        if busy { return; }
        busy = True;
        try { await after_plan_edit(await move_plan_workout(str(plan_state["week_id"]), day, target, local_today()), "Workout moved for this week."); }
        except Exception { message = "Could not move that workout. Started or rated workouts stay on their day."; }
        finally { busy = False; }
    }

    async def skip_one(day: int, skipped: bool) {
        if busy { return; }
        busy = True;
        try { await after_plan_edit(await skip_plan_workout(str(plan_state["week_id"]), day, skipped, local_today()), "Workout skipped. You can undo this in Plan." if skipped else "Skip undone."); }
        except Exception { message = "Could not change that workout. Started or rated workouts cannot be skipped."; }
        finally { busy = False; }
    }

    async def answer_checkin(answer: str) {
        if busy { return; }
        busy = True;
        try {
            plan_state = await save_weekly_checkin(str(plan_state["week_id"]), answer, local_today());
            week_preview = {};
            message = "Weekly check-in saved.";
        } except Exception { message = "Could not save your check-in. Reload if your workout week changed."; }
        finally { busy = False; }
    }

    async def handle_feedback(day_id: str, rating: str) {
        if busy {
            return;
        }
        busy = True;
        try {
            plan = await give_feedback(day_id, rating, local_today());
            week_preview = {};
            plan_state = await get_plan_state();
            message = "Workout logged. Only later unlogged workouts of the same type may change.";
        } except Exception {
            message = "Could not save feedback. This workout may already be logged.";
        } finally {
            busy = False;
        }
    }

    def edit_log(stamp: str) {
        log_date = stamp;
        log_steps = "0";
        log_extra = "0";
        log_calories = "0";
        log_miles = "0";
        log_minutes = "0";
        for l in logs {
            if l.date == stamp {
                log_steps = str(l.steps);
                log_extra = str(l.extra_activities or 0);
                log_calories = str(l.calories_burned);
                log_miles = str(l.run_miles);
                log_minutes = str(l.active_minutes);
            }
        }
        log_open = True;
    }

    async def handle_save_log() {
        if busy {
            return;
        }
        busy = True;
        try {
            if not log_extra.isdigit() or int(log_extra) > 100 {
                message = "Enter 0–100 additional activities.";
                return;
            }
            if not log_steps.isdigit()
                or not log_calories.isdigit()
                or not log_minutes.isdigit()
                or not log_miles.replace(".", "", 1).isdigit() {
                message = "Enter nonnegative numbers in every activity field.";
                return;
            }
            await save_log(
                log_date,
                int(log_steps),
                int(log_calories),
                float(log_miles),
                int(log_minutes),
                local_today(),
                int(log_extra)
            );
            logs = await get_logs();
            activity = await get_activity_summary(local_today());
            log_open = False;
            message = "Daily totals saved. Saving the same date replaces its totals.";
        } except Exception {
            message = "Could not save. Use a valid date through today, steps 0–100000, calories 0–20000, miles 0–200 and minutes 0–1440.";
        } finally {
            busy = False;
        }
    }

    async def handle_goal() {
        if busy {
            return;
        }
        busy = True;
        try {
            if not goal.isdigit() {
                message = "Enter a whole-number goal.";
                return;
            }
            await set_weekly_goal(int(goal));
            activity = await get_activity_summary(local_today());
            message = "Weekly activity goal saved.";
        } except Exception {
            message = "Choose a goal between 1 and 10080 minutes per week.";
        } finally {
            busy = False;
        }
    }

    async def open_current_week() {
        if busy {
            return;
        }
        busy = True;
        try {
            plan = await regenerate_plan(local_today());
            plan_state = await get_plan_state();
            meals = await meal_plan();
            week_preview = {};
            message = "This week's plan is ready. Saved workouts and ratings are preserved.";
        } except Exception {
            message = "Could not open this week. Your saved plan has not been replaced.";
        } finally {
            busy = False;
        }
    }

    async def show_next_week() {
        if busy { return; }
        busy = True;
        try {
            week_preview = await preview_next_week(local_today());
            preview_open = True;
        } except Exception {
            message = "Could not preview next week. Try again.";
        } finally { busy = False; }
    }


    async def break_suggestion() {
        try {
            if not sitting.isdigit() {
                message = "Enter sitting time as whole minutes.";
                return;
            }
            snack = await get_movement_break(int(sitting));
        } except Exception {
            message = "Enter sitting time between 0 and 1440 minutes.";
        }
    }

    async def export_pdf() {
        try {
            download_plan_pdf(plan_state);
            message = "Your plan PDF download has started.";
        } except Exception {
            message = "Could not export the PDF. Reload your saved plan and retry.";
        }
    }

    async def clear_data() {
        if busy
            or not window.confirm(
                "Delete your saved profile, plan history, food entries and activity logs? Your sign-in account will remain."
            ) {
            return;
        }
        busy = True;
        try {
            await clear_account_data();
            erase_offline();
            nav("/mobile-onboarding" if mobile else "/onboarding");
        } except Exception {
            message = "Could not delete saved data. Try again.";
        } finally {
            busy = False;
        }
    }

    today: PlanDay | None = None;
    for d in plan {
        if d.date == local_today() {
            today = d;
        }
    }
    p = profile;
    if loading {
        return
            <div className="min-h-svh flex items-center justify-center">
                Loading your plan…
            </div>;
    }
    if p is None {
        return
            <main className="mx-auto max-w-2xl px-6 py-24 text-center">
                <h1 className="text-2xl font-semibold">Welcome to Stride</h1>
                <p role="status">{message}</p>
                <Link to={"/mobile-onboarding" if mobile else "/onboarding"}>
                    <Button>Start onboarding</Button>
                </Link>
            </main>;
    }

    return
        <div className={"stride-dashboard min-h-svh bg-muted/40" + (" stride-mobile-version" if mobile else "")}>
            {show_tour and <Walkthrough onClose={lambda { show_tour = False; }} onNavigate={navigate_tour} activeTab={tab}/>}
            <header
                className="sticky top-0 z-20 border-b bg-background/90 backdrop-blur"
            >
                <div
                    className={"mx-auto flex min-h-16 max-w-6xl flex-wrap items-center gap-3 px-4 py-3 sm:px-6" + (" stride-mobile-header-row" if mobile else "")}
                >
                    <Link to={"/mobile" if mobile else "/app"} className="stride-brand flex items-center gap-2 font-semibold">
                        <BrandMark compact={True}/>
                        <span>Stride</span>
                    </Link>
                    <span className="text-sm text-muted-foreground">{p.name}</span>
                    <button type="button" className="quick-tour-button" onClick={lambda { show_tour = True; }}>Quick tour</button>
                    <div className={"ml-auto flex flex-wrap gap-2" + (" stride-mobile-actions" if mobile else "")}>
                        <Link to={"/mobile-onboarding" if mobile else "/onboarding"}>
                            <Button variant="outline" size="sm">
                                <HugeiconsIcon
                                    icon={Settings01Icon}
                                    className="size-4"
                                />
                                Edit profile
                            </Button>
                        </Link>
                        <Button size="sm" onClick={lambda { edit_log(local_today()); }}>
                            <HugeiconsIcon icon={PlusSignIcon} className="size-4"/>
                            Log activity
                        </Button>
                        <Button
                            variant="ghost"
                            size="sm"
                            onClick={lambda {
                                if not clear_for_logout() { return; }
                                jacLogout();
                                nav("/mobile-login" if mobile else "/login");
                            }}
                        >
                            <HugeiconsIcon icon={Logout01Icon} className="size-4"/>
                            Log out
                        </Button>
                    </div>
                </div>
            </header>
            <main className={"mx-auto flex max-w-6xl flex-col gap-6 px-4 py-8 sm:px-6" + (" stride-mobile-main" if mobile else "")}>
                <div className="flex flex-wrap items-end justify-between gap-4">
                    <div>
                        <h1 className="text-2xl font-semibold tracking-tight">
                            Your week at a glance
                        </h1>
                        <p className="text-sm text-muted-foreground">
                            {str(p.days_per_week)
                                + " workouts per week · "
                                + str(p.calorie_target)
                                + " kcal daily target · "
                                + ("no diet restriction" if p.diet == "none" else p.diet.replace("_", " ") + " diet")}
                        </p>
                    </div>
                    <Badge variant="secondary">
                        {p.goal.replace("_", " ").capitalize()}
                    </Badge>
                </div>
                {message
                    and <p
                        className="rounded-lg border bg-background p-3 text-sm"
                        role="status"
                        aria-live="polite"
                    >
                        {message}
                    </p>}
                <Tabs value={tab} onValueChange={lambda (v: str) { tab = v; }}>
                    <TabsList className={"flex flex-wrap h-auto" + (" stride-mobile-tabs" if mobile else "")}>
                        <TabsTrigger value="today">Today</TabsTrigger>
                        <TabsTrigger value="coach">Coach</TabsTrigger>
                        <TabsTrigger value="plan">Plan</TabsTrigger>
                        <TabsTrigger value="meals">Meals</TabsTrigger>
                        <TabsTrigger value="history">History</TabsTrigger>
                    </TabsList>
                    <TabsContent value="coach" className="pt-2">
                        <Card>
                            <CardContent className="pt-6">
                                <ChatCoach onPlanSaved={refresh}/>
                            </CardContent>
                        </Card>
                    </TabsContent>
                    <TabsContent value="today" className="flex flex-col gap-6 pt-2">
                        <Card>
                            <CardHeader>
                                <CardTitle>
                                    {today.title
                                        if today is not None
                                        else "No session in your saved plan for today"}
                                </CardTitle>
                                <CardDescription>
                                    {today.date
                                        if today is not None
                                        else "Check the Plan tab for your scheduled week."}
                                </CardDescription>
                            </CardHeader>
                            <CardContent className="flex flex-col gap-3">
                                {if today is not None {
                                    <WorkoutChecklist exercises={today.exercises} completed={today.completed} locked={busy or today.skipped or today.date > local_today()} logged_kcal={logged_energy(today.date)} onToggle={lambda (exercise: int, checked: bool) { toggle_exercise((today as PlanDay).order, exercise, checked); }}/>
                                    if today.is_rest {
                                        <p>
                                            Rest and recover. Optional gentle stretching if it feels good.
                                        </p>
                                    } elif today.skipped {
                                        <Badge variant="secondary">Skipped</Badge>
                                    } elif today.feedback {
                                        <Badge variant="secondary">
                                            Workout logged
                                        </Badge>
                                    } else {
                                        <p className="text-sm text-muted-foreground">
                                            How did your workout feel?
                                        </p>
                                        <div className="flex flex-wrap gap-2">
                                            <Button
                                                variant="outline"
                                                disabled={busy}
                                                onClick={lambda { handle_feedback(
                                                    str((today as PlanDay).order),
                                                    "too_easy"
                                                ); }}
                                            >
                                                Too easy
                                            </Button>
                                            <Button
                                                variant="outline"
                                                disabled={busy}
                                                onClick={lambda { handle_feedback(
                                                    str((today as PlanDay).order),
                                                    "just_right"
                                                ); }}
                                            >
                                                Just right
                                            </Button>
                                            <Button
                                                variant="outline"
                                                disabled={busy}
                                                onClick={lambda { handle_feedback(
                                                    str((today as PlanDay).order),
                                                    "too_hard"
                                                ); }}
                                            >
                                                Too hard
                                            </Button>
                                        </div>
                                    }
                                    <PlanChanges day={today as PlanDay} plan={plan} today={local_today()} busy={busy} onSwap={swap_one} onMove={move_one} onSkip={skip_one}/>
                                }}
                            </CardContent>
                        </Card>
                        <MissedWorkouts plan={plan} today={local_today()} busy={busy} onMove={move_one} onSkip={skip_one}/>
                        <WeeklyCheckIn state={plan_state} today={local_today()} busy={busy} onAnswer={answer_checkin}/>
                        <EnergyBalance target={p.calorie_target} day={local_today()} state={plan_state} logs={[{"date": row.date, "calories_burned": row.calories_burned} for row in logs]}/>
                        {if today is None {
                            <Card>
                                <CardContent className="flex flex-col gap-3 pt-6">
                                    <p>Your saved plan is for a different week. Open this week to restore a saved plan or generate one for today's calendar week.</p>
                                    <Button disabled={busy} onClick={open_current_week}>Open / generate this week</Button>
                                </CardContent>
                            </Card>
                        }}
                        <details className="rounded-xl border p-4"><summary>Activity, weekly goal and movement breaks</summary>
                        <div className="grid gap-6 md:grid-cols-2">
                            <Card>
                                <CardHeader>
                                    <CardTitle>Today's activity</CardTitle>
                                    <CardDescription>
                                        {local_today() + " · manually logged totals"}
                                    </CardDescription>
                                </CardHeader>
                                <CardContent className="flex flex-col gap-3">
                                    {if activity.get("logged_today") {
                                        <p className="text-2xl font-semibold">
                                            {str(activity["active_minutes"])
                                                + " active minutes"}
                                        </p>
                                        <p className="text-sm text-muted-foreground">
                                            {str(activity["steps"])
                                                + " steps · "
                                                + str(activity["calories_burned"])
                                                + " kcal · "
                                                + str(activity["run_miles"])
                                                + " miles"}
                                        </p>
                                    } else {
                                        <p>No activity logged for today yet.</p>
                                    } }
                                    <Button
                                        variant="outline"
                                        onClick={lambda { edit_log(local_today()); }}
                                    >
                                        Update today's totals
                                    </Button>
                                </CardContent>
                            </Card>
                            <Card>
                                <CardHeader>
                                    <CardTitle>Weekly activity goal</CardTitle>
                                    <CardDescription>
                                        {"Week of "
                                            + str(activity.get("week_start", ""))
                                            + " · your chosen goal"}
                                    </CardDescription>
                                </CardHeader>
                                <CardContent className="flex flex-col gap-3">
                                    <p className="text-2xl font-semibold">
                                        {str(activity.get("weekly_minutes", 0))
                                            + " / "
                                            + str(activity.get("goal", 150))
                                            + " min"}
                                    </p>
                                    <Progress value={activity.get("percent", 0)}/>
                                    <p className="text-sm text-muted-foreground">
                                        {str(activity.get("remaining", 0))
                                            + " minutes remaining. Progress includes logged active minutes only."}
                                    </p>
                                    <Field>
                                        <FieldLabel htmlFor="weekly-goal">
                                            Goal in minutes per week
                                        </FieldLabel>
                                        <Input
                                            id="weekly-goal"
                                            type="number"
                                            min="1"
                                            max="10080"
                                            value={goal}
                                            onChange={lambda (e: any) { goal = e.target.value; }}
                                        />
                                    </Field>
                                    <Button
                                        variant="outline"
                                        disabled={busy}
                                        onClick={handle_goal}
                                    >
                                        Save weekly goal
                                    </Button>
                                </CardContent>
                            </Card>
                        </div>
                        <Card>
                            <CardHeader>
                                <CardTitle>
                                    {str(activity.get("streak", 0))
                                        + " day activity streak"}
                                </CardTitle>
                                <CardDescription>
                                    Consecutive dates with recorded activity, ending today or yesterday.
                                </CardDescription>
                            </CardHeader>
                            <CardContent className="overflow-x-auto">
                                {if not logs {
                                    <p>No activity logged yet.</p>
                                } else {
                                    <table className="w-full text-left text-sm">
                                        <thead>
                                            <tr>
                                                <th className="p-3">Date</th>
                                                <th>Steps</th>
                                                <th>Active min</th>
                                                <th>kcal</th>
                                                <th>Miles</th>
                                                <th>Edit</th>
                                            </tr>
                                        </thead>
                                        <tbody>
                                            {for l in logs {
                                                <tr key={l.date} className="border-t">
                                                    <td className="p-3">{l.date}</td>
                                                    <td>{l.steps}</td>
                                                    <td>{l.active_minutes}</td>
                                                    <td>{l.calories_burned}</td>
                                                    <td>{l.run_miles}</td>
                                                    <td>
                                                        <Button
                                                            size="sm"
                                                            variant="ghost"
                                                            onClick={lambda { edit_log(
                                                                l.date
                                                            ); }}
                                                        >
                                                            Edit totals
                                                        </Button>
                                                    </td>
                                                </tr>
                                            }}
                                        </tbody>
                                    </table>
                                }}
                            </CardContent>
                        </Card>
                        <Card>
                            <CardHeader>
                                <CardTitle>A little room to move</CardTitle>
                                <CardDescription>
                                    An optional break based on sitting time you enter.
                                </CardDescription>
                            </CardHeader>
                            <CardContent className="flex flex-col gap-3">
                                <Field>
                                    <FieldLabel htmlFor="sitting">
                                        Minutes sitting since your last break
                                    </FieldLabel>
                                    <Input
                                        id="sitting"
                                        type="number"
                                        min="0"
                                        max="1440"
                                        value={sitting}
                                        onChange={lambda (e: any) { sitting = e.target.value; }}
                                    />
                                </Field>
                                <Button variant="outline" onClick={break_suggestion}>
                                    Suggest a movement break
                                </Button>
                                {if snack {
                                    if snack["suggested"] {
                                        <h3 className="font-medium">
                                            {snack["title"]}
                                        </h3>
                                        for line in snack["steps"] {
                                            <p key={line} className="text-sm">{line}</p>
                                        }
                                    } else {
                                        <p className="text-sm">
                                            No break reminder based on this entry. Move whenever it feels comfortable.
                                        </p>
                                    }
                                    <p className="text-xs text-muted-foreground">
                                        {snack["note"]}
                                    </p>
                                }}
                            </CardContent>
                        </Card>
                    </details>
                    </TabsContent>
                    <TabsContent value="plan" data-tour="plan" className="flex flex-col gap-4 pt-2">
                        {p.health_conditions.strip() and <aside className="injury-reminder" role="note">
                            <strong>Make room for how you feel</strong>
                            <p>{"Your note: “" + p.health_conditions + "”. Adjust the effort, repetitions or pace, take breaks, or skip a movement as needed. These recommendations do not account for your injury. Stop if a movement hurts."}</p>
                            <Link to={"/mobile-onboarding" if mobile else "/onboarding"}>Edit your note</Link>
                        </aside>}
                        <ProgressCalendar state={plan_state} logs={[{"date": row.date, "calories_burned": row.calories_burned} for row in logs]}/>
                        <div
                            className="flex flex-wrap items-center justify-between gap-3"
                        >
                            <h2 className="text-lg font-semibold">
                                {"Week of " + str(plan_state.get("start_date", ""))}
                            </h2>
                            <div className="flex flex-wrap gap-2">
                                <Button
                                    variant="outline"
                                    disabled={busy}
                                    onClick={export_pdf}
                                >
                                    Download PDF
                                </Button>
                                <Button
                                    variant="outline"
                                    disabled={busy}
                                    onClick={open_current_week}
                                >
                                    Open / generate this week
                                </Button>
                                <Button variant="outline" disabled={busy} onClick={show_next_week}>
                                    Preview next week
                                </Button>
                            </div>
                        </div>
                        <p className="text-sm text-muted-foreground">
                            {plan_state.get("memory_note", "")}
                        </p>
                        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
                            {for d in plan {
                                <Card key={d.date}>
                                    <CardHeader>
                                        <div
                                            className="flex items-center justify-between"
                                        >
                                            <CardTitle className="text-base">
                                                {d.day}
                                            </CardTitle>
                                            <Badge variant="secondary">
                                                {"Rest"
                                                    if d.is_rest
                                                    else (
                                                        "Skipped" if d.skipped else "Complete"
                                                            if len(d.completed) == len(d.exercises)
                                                            else "Workout"
                                                    )}
                                            </Badge>
                                        </div>
                                        <CardDescription>
                                            {d.date + " · " + d.title}
                                        </CardDescription>
                                    </CardHeader>
                                    <CardContent className="flex flex-col gap-3">
                                        <WorkoutChecklist exercises={d.exercises} completed={d.completed} locked={busy or d.skipped or d.date > local_today()} logged_kcal={logged_energy(d.date)} onToggle={lambda (exercise: int, checked: bool) { toggle_exercise(d.order, exercise, checked); }}/>
                                        {if not d.is_rest
                                            and not d.feedback and not d.skipped
                                            and d.date <= local_today() {
                                            <div className="flex flex-wrap gap-1">
                                                <Button
                                                    size="sm"
                                                    variant="outline"
                                                    disabled={busy}
                                                    onClick={lambda { handle_feedback(
                                                        str(d.order), "too_easy"
                                                    ); }}
                                                >
                                                    Too easy
                                                </Button>
                                                <Button
                                                    size="sm"
                                                    variant="outline"
                                                    disabled={busy}
                                                    onClick={lambda { handle_feedback(
                                                        str(d.order), "just_right"
                                                    ); }}
                                                >
                                                    Just right
                                                </Button>
                                                <Button
                                                    size="sm"
                                                    variant="outline"
                                                    disabled={busy}
                                                    onClick={lambda { handle_feedback(
                                                        str(d.order), "too_hard"
                                                    ); }}
                                                >
                                                    Too hard
                                                </Button>
                                            </div>
                                        }}
                                        <PlanChanges day={d} plan={plan} today={local_today()} busy={busy} onSwap={swap_one} onMove={move_one} onSkip={skip_one}/>
                                        {d.is_rest
                                            and <p
                                                className="text-sm text-muted-foreground"
                                            >
                                                Take the day off. Optional gentle stretching.
                                            </p>}
                                    </CardContent>
                                </Card>
                            }}
                        </div>
                    </TabsContent>
                    <TabsContent value="meals" className="flex flex-col gap-4 pt-2">
                        <Nutrition key={local_today()} photos={True} day={local_today()} plan={plan} logs={logs} target={p.calorie_target} state={plan_state}/>
                        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
                            {for m in meals {
                                <Card key={m["name"]}>
                                    <CardHeader>
                                        <CardDescription>{m["meal"]}</CardDescription>
                                        <CardTitle className="text-lg">
                                            {m["name"]}
                                        </CardTitle>
                                    </CardHeader>
                                    <CardContent className="flex flex-col gap-3">
                                        <a
                                            href={m["video"]["url"]}
                                            target="_blank"
                                            rel="noopener noreferrer"
                                            className="block overflow-hidden rounded-lg border"
                                            aria-label={"Watch recipe video for "
                                                + m["name"]}
                                        >
                                            <img
                                                className="aspect-video w-full object-cover"
                                                src={m["video"]["fallback"]}
                                                alt={"Recipe video: " + m["name"]}
                                                loading="lazy"
                                            />
                                            <span
                                                className="block p-2 text-sm text-primary"
                                            >
                                                Watch recipe video ↗
                                            </span>
                                        </a>
                                        <p className="text-sm text-muted-foreground">
                                            {m["detail"]}
                                        </p>
                                        <strong>
                                            {"≈ "
                                                + str(m["calories"])
                                                + " kcal per serving"}
                                        </strong>
                                    </CardContent>
                                </Card>
                            }}
                        </div>
                        <p className="text-sm text-muted-foreground">
                            Meal ideas are examples, not a complete daily menu. They do not add up to your user-entered calorie target. Recipe videos may use different portions or ingredients.{" " + ("Halal and kosher ideas avoid restricted ingredients, but whether a meal is halal or kosher depends on certified ingredients and preparation." if p.diet in ["halal", "kosher"] else "")}
                        </p>
                    </TabsContent>
                    <TabsContent value="history" className="flex flex-col gap-4 pt-2">
                        <ChatHistory/>
                        <ProgressCalendar state={plan_state} logs={[{"date": row.date, "calories_burned": row.calories_burned} for row in logs]}/>
                        <h2 className="text-lg font-semibold">Previous weeks</h2>
                        {if not plan_state.get("history", []) {
                            <p className="text-sm text-muted-foreground">
                                Earlier weeks appear here when you open a later calendar week. Saved future weeks are retained until their dates arrive.
                            </p>
                        }}
                        {for week in plan_state.get("history", []) {
                            <Card key={week["week_id"]}>
                                <CardHeader>
                                    <CardTitle>
                                        {"Week of " + week["start_date"]}
                                    </CardTitle>
                                </CardHeader>
                                <CardContent className="flex flex-col gap-2">
                                    {for day in week["plan"] {
                                        <div key={day["date"]} className="text-sm">
                                            <strong>
                                                {day["day"] + " · " + day["title"]}
                                            </strong>
                                            {for e in day["exercises"] {
                                                <p
                                                    key={e["name"]}
                                                    className="text-muted-foreground"
                                                >
                                                    {e["name"]
                                                        + " · "
                                                        + (
                                                            str(e.get("duration"))
                                                                + " min"
                                                                if e.get("duration")
                                                                else str(e["sets"])
                                                                    + " × "
                                                                    + str(e["reps"])
                                                        )}
                                                </p>
                                            }}
                                            <span>
                                                {"Feedback: "
                                                    + str(
                                                        week["feedback"].get(
                                                            str(day["index"]),
                                                            "Not logged"
                                                        )
                                                    )}
                                            </span>
                                        </div>
                                    }}
                                </CardContent>
                            </Card>
                        }}
                        <Card>
                            <CardHeader>
                                <CardTitle>Your saved data</CardTitle>
                                <CardDescription>
                                    Delete your profile, plan history, food entries and activity logs from this server. Your sign-in account stays.
                                </CardDescription>
                            </CardHeader>
                            <CardContent>
                                <Button variant="outline" disabled={busy} onClick={clear_data}>
                                    Delete saved Stride data
                                </Button>
                            </CardContent>
                        </Card>
                    </TabsContent>
                </Tabs>
            </main>
            <Dialog open={preview_open} onOpenChange={lambda (o: any) { preview_open = o as bool; }}>
                <DialogContent className="sm:max-w-2xl max-h-[85vh] overflow-y-auto">
                    <DialogHeader>
                        <DialogTitle>{"Next week preview · " + str(week_preview.get("start_date", ""))}</DialogTitle>
                    </DialogHeader>
                    <p className="text-sm text-muted-foreground">
                        Preview only. Your current plan, ratings and history have not changed.
                        New previews may change after feedback or preference edits.
                    </p>
                    {for day in week_preview.get("plan", []) {
                        <div key={day["date"]} className="border-t pt-2 text-sm">
                            <strong>{day["date"] + " · " + day["title"]}</strong>
                            {for e in day["exercises"] {
                                <p key={e["name"]}>
                                    {e["name"] + " · " + (str(e.get("duration")) + " min" if e.get("duration") else str(e["sets"]) + " × " + str(e["reps"]))}
                                </p>
                            }}
                        </div>
                    }}
                    <Button variant="outline" onClick={lambda { preview_open = False; }}>Close preview</Button>
                </DialogContent>
            </Dialog>
            <Dialog
                open={log_open}
                onOpenChange={lambda (o: any) { log_open = o as bool; }}
            >
                <DialogContent className="sm:max-w-md">
                    <DialogHeader>
                        <DialogTitle>Daily activity totals</DialogTitle>
                    </DialogHeader>
                    <div className="flex flex-col gap-3">
                        <p className="text-sm text-muted-foreground">
                            Enter totals for one date. Existing totals for that date will be replaced.
                        </p>
                        <Field>
                            <FieldLabel htmlFor="log-date">Date</FieldLabel>
                            <Input
                                id="log-date"
                                type="date"
                                max={local_today()}
                                value={log_date}
                                onChange={lambda (e: any) { edit_log(e.target.value); }}
                            />
                        </Field>
                        <Field>
                            <FieldLabel htmlFor="log-extra">Additional activities completed (exclude workouts marked done in Plan)</FieldLabel>
                            <Input id="log-extra" type="number" min="0" max="100" value={log_extra} onChange={lambda (e: any) { log_extra = e.target.value; }}/>
                        </Field>
                        <Field>
                            <FieldLabel htmlFor="log-steps">
                                Steps (0–100000)
                            </FieldLabel>
                            <Input
                                id="log-steps"
                                type="number"
                                min="0"
                                max="100000"
                                value={log_steps}
                                onChange={lambda (e: any) { log_steps = e.target.value; }}
                            />
                        </Field>
                        <Field>
                            <FieldLabel htmlFor="log-minutes">
                                Active minutes (0–1440)
                            </FieldLabel>
                            <Input
                                id="log-minutes"
                                type="number"
                                min="0"
                                max="1440"
                                value={log_minutes}
                                onChange={lambda (e: any) { log_minutes = e.target.value; }}
                            />
                        </Field>
                        <Field>
                            <FieldLabel htmlFor="log-calories">
                                Additional activity kcal (0–20000; exclude checked workouts)
                            </FieldLabel>
                            <Input
                                id="log-calories"
                                type="number"
                                min="0"
                                max="20000"
                                value={log_calories}
                                onChange={lambda (e: any) { log_calories = e.target.value; }}
                            />
                        </Field>
                        <Field>
                            <FieldLabel htmlFor="log-miles">
                                Run miles (0–200)
                            </FieldLabel>
                            <Input
                                id="log-miles"
                                type="number"
                                min="0"
                                max="200"
                                step="0.1"
                                value={log_miles}
                                onChange={lambda (e: any) { log_miles = e.target.value; }}
                            />
                        </Field>
                        {message and <p className="text-sm" role="status">{message}</p>}
                    </div>
                    <DialogFooter>
                        <Button
                            variant="outline"
                            disabled={busy}
                            onClick={lambda { log_open = False; }}
                        >
                            Cancel
                        </Button>
                        <Button disabled={busy} onClick={handle_save_log}>
                            {"Saving…" if busy else "Save totals"}
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>
        </div>;
}
