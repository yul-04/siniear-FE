# Community API fixtures

`gcp_community_get.json` contains only the member account's group, meeting,
registration and recommendation GET responses from the backend team's
`discord/GCP_GET_SNAPSHOT.json` (2026-11-18 17:11 KST).
These are synthetic shared test records, not live profile data or credentials.
Production counts, dates, registration IDs and versions are always read from the API.

POST/DELETE tests use an in-process HTTP mock. `api_live_test.dart` is opt-in
and makes GET requests only against the configured server.
