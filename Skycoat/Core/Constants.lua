local _, A = ...

A.weatherNames = {
    indoors="Indoors", clear="Clear", rain="Rain", snow="Snow", sand="Sandstorm", misc="Other",
    unknown="Unknown", storm="Storm", fog="Fog", frost="Frost", dew="Dew", wind="Wind",
}
A.levelNames = { "Light", "Moderate", "Heavy" }
-- Saved tier IDs are stable. Palettes own coverage, never the material clock.
A.effectProfiles = { "Subtle", "Balanced", "Immersive" }

A.slots = 10 -- Number of deposit sites in saved states from the contour model.

-- Settings and chat list every mode without loading its implementation.
A.modeCommands = {lang="extended", kanten="edges", schmelze="thaw", schmiede="forge",
    klimawechsel="climate-tour", sandsturm="sandstorm"}
A.modeNames = {
    live = "Live", demo = "Weather journey", lang = "Extended weather study", loop = "Five-second loop",
    schmelze = "Snow to sunshine", kanten = "Weathered edges", schmiede = "Mountain to forge",
    klimawechsel = "Jungle and desert", sandsturm = "Tanaris sandstorm",
    material = "Surface deposits", test = "Manual test",
}
