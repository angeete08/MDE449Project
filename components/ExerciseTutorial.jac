import from ..exercise_resources { exercise_resource }

def:pub ExerciseTutorial(name: str) -> JsxElement {
    url = exercise_resource(name);
    return <span>{if url { <a href={url} target="_blank" rel="noopener noreferrer" aria-label={"Instructions for " + name}>Instructions ↗</a> } else { <span>Instructions unavailable</span> }}</span>;
}
