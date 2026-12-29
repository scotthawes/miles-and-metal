# Rebrand to Soleus

Status: implemented 2026-12-29 (follow-up to `rebrand-miles-and-metal.md`).

## Scope

- User-facing name changed from **Miles & Metal** to **Soleus** (one word: the
  deep endurance calf muscle both running and lifting depend on) across the
  17 locale files, app title, Android label, About hero, onboarding, home
  widgets, share cards, wear title, notifications and exported
  PDF/GPX/share files.
- Persian locale brand strings ("Gymo") also updated to Soleus.
- GPLv3 §7(b) attribution unchanged: **Based on GymMane by InlitX**.
- Internal compatibility identifiers unchanged: `com.gymmane.app`,
  `gymmane_v1`, backup entry `gymmane.json`, method channels, Dart package
  name `gymmane`, and the GitHub repo slug (`scotthawes/miles-and-metal`)
  that in-app source/issues links point at.

## Known collision (accepted, personal-use only)

- "Soleus" is also used by an independent iOS workout tracker in TestFlight
  and by the legacy Soleus fitness-band brand. Fine for a personal-use fork;
  revisit before any public release (see `rebrand-miles-and-metal.md`
  deferred items for the store-identity work that would also be needed).

## Deferred

- Repo rename on GitHub, application-ID change, Dart package rename, new
  icon / store metadata — same deferred list as the previous rebrand.
