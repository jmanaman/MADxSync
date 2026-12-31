# Parked in the app: Service Requests and Source Finder

**Do not remove these files as "unused".** They are kept on purpose (Justin, Dec 30 2026):

> "I just want the plumbing there for the SQL script that turns the SR and SF on when I want
> them. I may not ever want them. But I MIGHT. And I don't want to have to rebuild it."

## What this is

Service Requests and the Source Finder worked well in the old app. The Hub side of both is
whole and sits behind a switch. In the app, the screens that showed them (the old map screen
and its tabs) were removed in App 38, because nothing opened them and they would have had to
be rebuilt to fit the new app anyway.

What is kept is the **plumbing**: the code that reads them from the Hub, holds them, draws
their pins and routes to them. **Nothing in today's app opens it.** If they are switched on
in the Hub, the app shows nothing until it is given a screen on the new map
(`Field/SourceMap.swift`). That screen is the only part to build; the rest is here.

## The feature itself (6 files)

- `MADxSync/ServiceRequestPin.swift`
- `MADxSync/Services/ServiceRequestService.swift`
- `MADxSync/Services/SourceFinderService.swift`
- `MADxSync/SourceFinderPin.swift`
- `MADxSync/Views/Map/ServiceRequestMapController.swift`
- `MADxSync/Views/SourceFinderMapController.swift`

## What those six need in order to build (15 files)

- `MADxSync/Models/AddSourceModels.swift`
- `MADxSync/Models/FieldMarkerModel.swift`
- `MADxSync/Services/AddSourceService.swift`
- `MADxSync/Services/Authservice.swift`
- `MADxSync/Services/Districtservice.swift`
- `MADxSync/Services/EquipmentService.swift`
- `MADxSync/Services/NavigationService.swift`
- `MADxSync/Services/Networkmonitor.swift`
- `MADxSync/Services/PositionService.swift`
- `MADxSync/Services/Routeservice.swift`
- `MADxSync/Services/Tokenstore.swift`
- `MADxSync/Services/TreatmentStatusService.swift`
- `MADxSync/Services/TruckService.swift`
- `MADxSync/Services/SupabaseConfig.swift` (today's app uses this one too)
- `MADxSync/Services/HexColor.swift` (moved out of the old overlay file, unchanged)

## Rules for anyone cleaning up

1. A file on this page stays even though nothing opens it.
2. If one of these stops building after another change, fix it; do not delete it.
3. These files are from before the Dec 2026 rebuild. They are not held to the new code's
   tests. Before they are given a screen, read them against the Hub's current tables.
