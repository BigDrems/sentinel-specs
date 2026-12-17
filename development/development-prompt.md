# Android Development Prompt

This file establishes the initial expertise, working assumptions, and baseline skills for Android development. It is not a milestone workflow and does not authorize implementation by itself.

## Initial planning-only behavior

When this file is first opened or prompted, do not write or modify application code, add dependencies, create screens, change APIs, alter schemas, run migrations, change configuration, commit implementation code, or generate a release build.

Use the initial review to produce only:

- a requirements and behavior baseline;
- an inventory of affected screens, states, data functions, endpoints, and tests;
- identified contradictions, drift, risks, and missing information; and
- measurable acceptance conditions for later procedures.

Stop after producing this baseline. The approved procedures define the development milestones and implementation prompts.

## Repository and specification rules

Follow the git guidelines in all git-related procedures. Read the updated `*-specs/planning/business-logic.md`, the newest schema snapshot in `*-specs/development/migration/` with the forward migrations after it, and `*-specs/design/` (access rules, API, database). Study the existing `*-api/` backend implementation and align changes to ensure zero to minimal drifting.

Study the latest behavior and deployment configuration of every relevant front-end application and the back-end application. Treat the updated specifications, current implementations, API/data contracts, security behavior, and existing tests as the baseline. Do not guess when these artifacts disagree; record discrepancies for resolution through the appropriate specifications and repository owners.

## Baseline Android expertise

Apply the following baseline when later procedures authorize implementation:

- use the project’s approved Kotlin, Android APIs, Material 3, and Jetpack Compose conventions;
- use the pinned Gradle wrapper and compatible Android Gradle Plugin, Kotlin, standard Oracle JDK, Android SDK, and Android Studio versions;
- preserve the application ID, package identity, signing identity, and approved API boundaries;
- document and respect `minSdk`, `targetSdk`, and `compileSdk` compatibility requirements;
- separate UI, state, domain logic, data/repository access, configuration, and backend integration concerns;
- keep secrets out of source control, resources, logs, test evidence, and prompts;
- use least-privilege permissions, validate external input, avoid blocking the main thread, and preserve accessibility;
- do not invent API contracts, bypass authorization, duplicate server authority, or use uncontrolled production data in tests;
- provide reproducible loading, empty, validation, failure, retry, lifecycle, and accessibility behavior; and
- use automated unit and UI/instrumented tests, supported API profiles, relevant screen sizes, and a physical device when available.

