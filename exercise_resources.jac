"""Specific exercise instructions; external pages require connectivity."""
glob EXERCISE_RESOURCES: dict[str, str] = {
    "Chair squat": "https://www.strengthlog.com/chair-squats/",
    "Incline push-up": "https://www.strengthlog.com/incline-push-up/",
    "Glute bridge": "https://www.strengthlog.com/glute-bridge/",
    "Reverse lunge": "https://www.strengthlog.com/reverse-body-weight-lunges/",
    "Calf raise": "https://www.strengthlog.com/standing-calf-raise/",
    "Dead bug": "https://www.strengthlog.com/dead-bugs/",
    "Goblet squat": "https://www.strengthlog.com/goblet-squat/",
    "Dumbbell floor press": "https://www.strengthlog.com/dumbbell-floor-press/",
    "Dumbbell row": "https://www.strengthlog.com/dumbbell-row/",
    "Dumbbell reverse lunge": "https://www.strengthlog.com/reverse-dumbbell-lunge/",
    "Dumbbell shoulder press": "https://www.strengthlog.com/dumbbell-shoulder-press/",
    "Dumbbell Romanian deadlift": "https://www.strengthlog.com/dumbbell-romanian-deadlift/",
    "Leg press": "https://www.strengthlog.com/leg-press/",
    "Chest press machine": "https://www.strengthlog.com/machine-chest-press/",
    "Seated cable row": "https://www.strengthlog.com/cable-close-grip-seated-row/",
    "Leg curl machine": "https://www.strengthlog.com/seated-leg-curl/",
    "Lat pulldown": "https://www.strengthlog.com/lat-pulldown-with-pronated-grip/",
    "Cable chest press": "https://www.strengthlog.com/cable-chest-press/",
    "Bird dog": "https://www.youtube.com/watch?v=ZdAHe9_HeEw",
    "Wall push-up": "https://www.nhs.uk/live-well/exercise/strength-exercises/",
    "Brisk walk or comfortable march": "https://www.nhs.uk/live-well/exercise/walking-for-health/",
    "Gentle mobility": "https://www.nhs.uk/live-well/exercise/flexibility-exercises/"
};

def exercise_resource(name: str) -> str {
    return EXERCISE_RESOURCES.get(name, "");
}
