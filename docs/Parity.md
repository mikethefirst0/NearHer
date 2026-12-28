# Parity

| ID | Test | Scenario | Role | Android | Web | Dart test |
|---|---|---|---|---|---|---|
| 1 | src/tests/AndroidNativeFeatures.test.ts | hides Android-only icon controls in web environment | pending | pending | pending | pending |
| 2 | src/tests/AndroidNativeFeatures.test.ts | preserves GinJavaBridge `this` receiver for icon switching and deep links | partial: Flutter MethodChannel instead of JS bridge | launcher switch on device unverified; deep links pending | pending | forher_test.dart: mocked switch and return |
| 3 | src/tests/AndroidNativeFeatures.test.ts | registers both activity-aliases and DayStatusTileService in AndroidManifest.xml | owner | ported | aapt manifest check | DayTile.kt + preview aliases |
| 4 | src/tests/AndroidNativeUX.test.ts | closes open menu and modals before PartnerPreview, history navigation, and minimize | both | Preview 0.27 launch only | not run | adapted demo route priority: welcome_test + render_test, rotation and no writes; native minimize not tested |
| 5 | src/tests/AndroidNativeUX.test.ts | validates Material You JSON and preserves GinJavaBridge `this` receiver | both | adapted: MethodChannel `accent` returns system_accent1_600 on Android 12+, not verified on device | not applicable | settings_page_test.dart: mocked accent |
| 6 | src/tests/AndroidNativeUX.test.ts | applies dynamic CSS properties when enabled and clears them cleanly on fallback | both | adapted: theme "Material You" seeds the colour scheme, falls back to the base palette without an accent | fallback palette | settings_page_test.dart + navigation_test.dart |
| 7 | src/tests/AnimatedQrReceiveModal.test.tsx | assembles multi-frame animated QR frames, decrypts snapshot, and calls onSnapshotImported | pair | pending | pending | qr_details_test / protected reversed frames and duplicate |
| 8 | src/tests/AnimatedQrTransfer.test.ts | encodes and reassembles plain and encrypted JSON payloads across multiple frames | pair | pending | pending | qr_details_test + flow + tool/check_v1 |
| 9 | src/tests/AutoSyncAndP2p.test.ts | encrypts, uploads, downloads, and decrypts PartnerSnapshot automatically via transport adapter | both | pending | pending | sync_test: relay and WebDAV loopback |
| 10 | src/tests/AutoSyncAndP2p.test.ts | adapts SyncTransport via createAutoSyncTransportAdapter | both | pending | pending | adapted / Wire |
| 11 | src/tests/AutoSyncAndP2p.test.ts | checks WebRTC P2P support and encodes/decodes UTF-8 signaling codes safely | pending | pending | pending | pending |
| 12 | src/tests/AutoSyncAndP2p.test.ts | sends and receives encrypted PartnerSnapshot over mocked RTCPeerConnection | pending | pending | pending | pending |
| 13 | src/tests/AutoTypicalLengths.test.ts | needs 3 completed cycles (current ignored) | pending | pending | pending | pending |
| 14 | src/tests/AutoTypicalLengths.test.ts | uses median and detects regular cycle | owner | pending | pending | flow + tool/check_v1 |
| 15 | src/tests/AutoTypicalLengths.test.ts | applies only when auto enabled and value differs | pending | pending | pending | pending |
| 16 | src/tests/Clipboard.test.ts | returns false for empty strings without touching clipboard | pending | pending | pending | pending |
| 17 | src/tests/Clipboard.test.ts | uses Android bridge copyToClipboard with bound `this` receiver | owner | pending | pending | adapted: Flutter Clipboard, benchmarks_test: explicit tap only |
| 18 | src/tests/Clipboard.test.ts | falls back to navigator.clipboard.writeText when Android bridge is absent or returns false | pending | pending | pending | pending |
| 19 | src/tests/Clipboard.test.ts | falls back to document.execCommand('copy') and cleans up textarea when Clipboard API rejects | pending | pending | pending | pending |
| 20 | src/tests/Clipboard.test.ts | returns false when all clipboard mechanisms fail | pending | pending | pending | pending |
| 21 | src/tests/CycleExclusion.test.ts | skips cycles marked excludeFromPrediction in cycle and period averages | pending | pending | pending | pending |
| 22 | src/tests/CycleExclusion.test.ts | handles empty/fallback state safely when all cycles are excluded | pending | pending | pending | pending |
| 23 | src/tests/CycleExclusion.test.ts | handles fallback when only one cycle exists and is excluded | pending | pending | pending | pending |
| 24 | src/tests/CycleExclusion.test.ts | preserves backward compatibility with legacy records lacking excludeFromPrediction | pending | pending | pending | pending |
| 25 | src/tests/CycleExclusion.test.ts | preserves excludeFromPrediction flags when regenerating cycles via getNewCyclesHistory | pending | pending | pending | pending |
| 26 | src/tests/CyclePredictionInsights.test.ts | computes high confidence and ±1 day margin for regular cycles | owner | pending | pending | planning: trip range |
| 27 | src/tests/CyclePredictionInsights.test.ts | excludes cycles marked excludeFromPrediction | owner | pending | pending | planning: backtest exclusions |
| 28 | src/tests/CyclePredictionInsights.test.ts | computes low confidence and wider margin for irregular cycles | owner | pending | pending | partial / projection margin |
| 29 | src/tests/CyclePredictionInsights.test.ts | detects BBT temperature shift when recent 3 days are >= 0.2C above baseline | owner | pending | pending | features: Six measurements |
| 30 | src/tests/CyclePredictionInsights.test.ts | analyzes symptom patterns and cycle health notes | owner | pending | pending | partial / period_pair_test: per-field denominators, adjacent periods and diary drilldown; no cycle health notes |
| 31 | src/tests/CycleProfileSettings.test.tsx | normalizes untrusted and out-of-range CycleProfileSettings | pending | pending | pending | pending |
| 32 | src/tests/CycleProfileSettings.test.tsx | requires opt-in, non-paused state, and at least 3 non-excluded periods for fertile window | owner | pending | pending | fertility_test / count within limit, pause, excluded, discreet |
| 33 | src/tests/CycleProfileSettings.test.tsx | suppresses forecasts, phase estimates, notifications, and partner forecast when pausePredictions is true while keeping entries intact | owner | pending | pending | partial / flow, no notifications |
| 34 | src/tests/CycleProfileSettings.test.tsx | applies typicalCycleLength and typicalPeriodLength to single-cycle calculations and new period marking | owner | pending | pending | cycle_profile_test, details_test / manual override |
| 35 | src/tests/CycleProfileSettings.test.tsx | persists and loads cycleProfileSettings via storage | owner | pending | pending | Journal roundtrip and legacy defaults / cycle_profile_test |
| 36 | src/tests/CycleProfileSettings.test.tsx | renders Your cycle section and dispatches updates for life phase, lengths, pause, and fertile window | owner | pending | pending | cycle_profile_test + fertility_test / pause in preferences |
| 37 | src/tests/CycleProfileSettings.test.tsx | shows minimum periods reminder when fertile window is enabled with fewer than 3 periods | owner | pending | pending | fertility_test / reminder and pause |
| 38 | src/tests/CycleProfileSettings.test.tsx | renders Menu as full-screen SettingsPage without ion-menu and filters categories | both | pending | pending | settings_page_test / search, filters, pinned controls |
| 39 | src/tests/CycleProfileSettings.test.tsx | enforces stepper bounds at min/max values | owner | pending | pending | cycle_profile_test: 21-day cycle lower limit and 10-day period upper limit |
| 40 | src/tests/CycleProfileSettings.test.tsx | hides fertility chance on TabHome when disabled or under 3 periods, and shows paused state when paused | owner | pending | pending | adapted: only estimated dates, no likelihood claims / fertility_test + Calendar |
| 41 | src/tests/CycleReport.test.ts | computes averages, min/max deviations, and start/end dates for 6m and 12m windows | owner | pending | pending | import_history_test: 6m stats and end dates; 12m empty |
| 42 | src/tests/CycleReport.test.ts | handles empty history cleanly in stats, CSV, and printable HTML | owner | pending | pending | import_history_test: empty report and printable HTML |
| 43 | src/tests/CycleReport.test.ts | escapes CSV commas, quotes, newlines, and spreadsheet formulas while preserving negative numbers | pending | pending | pending | pending |
| 44 | src/tests/CycleReport.test.ts | exports CSV and printable HTML via FileShareAdapter and stays isolated from PartnerSnapshot | owner | pending | pending | partial / features: Report |
| 45 | src/tests/DailyHabits.test.tsx | persists habits and completions by YYYY-MM-DD date in storage | owner | pending | pending | features: Preview 0.1 |
| 46 | src/tests/DailyHabits.test.tsx | resets completed state for a new date while preserving previous dates | pending | pending | pending | pending |
| 47 | src/tests/DailyHabits.test.tsx | enforces max 5 customizable habits and cleans removed habit IDs from date records | owner | pending | pending | partial / archive retains history |
| 48 | src/tests/DailyHabits.test.tsx | never includes daily habits or habit history in PartnerSnapshot | owner | pending | pending | flow: Only opted-in fields |
| 49 | src/tests/DailyHabits.test.tsx | renders checklist in TabHome only when enabled and triggers haptics on toggle | pending | pending | pending | pending |
| 50 | src/tests/ExternalImport.test.ts | normalizes YYYY-MM-DD, ISO timestamps, and DD.MM.YYYY | owner | pending | pending | external.dart: ISO and DD.MM.YYYY |
| 51 | src/tests/ExternalImport.test.ts | rejects impossible calendar dates, out-of-range years, and ambiguous formats | owner | pending | pending | planning: invalid dates |
| 52 | src/tests/ExternalImport.test.ts | parses Drip top-level array, ignores exclude/spotting, and groups periods | owner | pending | pending | planning: Drip |
| 53 | src/tests/ExternalImport.test.ts | supports Drip wrapper objects with cycleDays or data arrays | owner | pending | pending | planning: wrapper |
| 54 | src/tests/ExternalImport.test.ts | parses Clue daily category log CSV and ignores non-period/spotting rows | owner | pending | pending | planning: Clue |
| 55 | src/tests/ExternalImport.test.ts | parses Flo cycle-start CSV formats (end date, period length, start-only, semicolon DD.MM.YYYY, and Date/Event) | owner | pending | pending | partial / starts only retained as single marks |
| 56 | src/tests/ExternalImport.test.ts | skips duplicate YYYY-MM-DD start dates without overwriting existing cycles | owner | pending | pending | planning: conflict preview |
| 57 | src/tests/ExternalImport.test.ts | deduplicates internal duplicates within the same file and reports them in preview | owner | pending | pending | planning: daily duplicate |
| 58 | src/tests/ExternalImport.test.ts | returns newCyclesCount 0 when all imported cycles are already present | owner | pending | pending | transfer.dart: additions empty |
| 59 | src/tests/ExternalImport.test.ts | rejects oversized, empty, NUL-containing, malformed JSON, Peri backup, and unknown formats | owner | pending | pending | import_history_test: invalid inputs, limit 8 MiB, NearHer / Peri v1 dates intentionally supported |
| 60 | src/tests/ExternalImport.test.ts | ignores corrupted CSV rows while preserving valid cycles and reporting skippedRows | owner | pending | pending | import_history_test: mixed CSV recovers valid dates |
| 61 | src/tests/ExternalImport.test.ts | rejects excessive/non-numeric period_length and returns INVALID_DATA when all rows are invalid | owner | pending | pending | import_history_test: invalid durations rejected |
| 62 | src/tests/ExternalImportModal.test.tsx | renders preview summary, duplicate and skipped-rows warnings, and invokes callbacks | owner | pending | pending | import_history_test + import_flow_test: selection, cancellation, duplicates, optional flow on synthetic files, no overwrite |
| 63 | src/tests/ExternalImportModal.test.tsx | disables import button when all cycles are duplicates and warns on storage cap | owner | pending | pending | partial / no additions disables apply |
| 64 | src/tests/ExternalImportModal.test.tsx | renders 'Импорт из другого приложения' entry in Menu | owner | pending | pending | preferences: import/export |
| 65 | src/tests/GoogleDriveOneTapSync.test.ts | extracts Google Drive file IDs from raw IDs and share URLs | pending | pending | pending | pending |
| 66 | src/tests/GoogleDriveOneTapSync.test.ts | refuses sync before calling Google auth when sharing is disabled or no fields are selected | pending | pending | pending | pending |
| 67 | src/tests/GoogleDriveOneTapSync.test.ts | performs first one-tap sync: authorizes via built-in Google API, generates pairing key, encrypts allowlist snapshot, and uploads | pending | pending | pending | pending |
| 68 | src/tests/GoogleDriveOneTapSync.test.ts | clears cached token and retries once on HTTP 401, and recreates file on HTTP 404 | pending | pending | pending | pending |
| 69 | src/tests/GoogleDriveOneTapSync.test.ts | propagates built-in Google auth failures (CANCELED / DEVELOPER_NOT_CONFIGURED / PLAY_SERVICES_UNAVAILABLE) | pending | pending | pending | pending |
| 70 | src/tests/GoogleDriveOneTapSync.test.ts | downloads and decrypts partner snapshot from a Google Drive share URL | pending | pending | pending | pending |
| 71 | src/tests/GoogleDriveOneTapSync.test.ts | keeps strict `this` binding on Android GinJavaBridge for Google Drive auth | pending | pending | pending | pending |
| 72 | src/tests/HomeAndUiPolish.test.tsx | normalizes, expands ranges in both directions, respects filters, and adds spans | pending | pending | pending | pending |
| 73 | src/tests/HomeAndUiPolish.test.tsx | renders TabHome hero with non-floating single-cycle status and opens multi-select calendar | pending | pending | pending | pending |
| 74 | src/tests/HomeAndUiPolish.test.tsx | renders indented lists in PartnerPreview | pending | pending | pending | pending |
| 75 | src/tests/HomeAndUiPolish.test.tsx | links 'Отправить сводку партнёру' with the pair code actions inside one bundle | pending | pending | pending | pending |
| 76 | src/tests/HomeAndUiPolish.test.tsx | declutters SupportSettingsPanel with 3 flat sections and collapsible warm messages | pending | pending | pending | pending |
| 77 | src/tests/HomeAndUiPolish.test.tsx | shows 1-tap Undo snackbar after marking period and restores previous cycles | pending | pending | pending | pending |
| 78 | src/tests/HomeAndUiPolish.test.tsx | renders calendar legend matching prediction pause and fertility settings | pending | pending | pending | pending |
| 79 | src/tests/HomeAndUiPolish.test.tsx | shows aria-pressed and accurate local/shared privacy hint on TodayStatusChips | owner | pending | pending | ChoiceChip selected, StatusPrivacy / conversation_test |
| 80 | src/tests/IntimacyGuide.test.tsx | covers all 5 cycle phases + pms with non-empty Russian and English translations | both | pending | pending | partial / Russian only |
| 81 | src/tests/IntimacyGuide.test.tsx | enforces non-medical, non-contraceptive, and continuous-safety guardrails | both | pending | pending | Guide and IntimacyPage, 8 ungated topics, consent and NHS references; care_collection_test |
| 82 | src/tests/IntimacyGuide.test.tsx | toggles content, orders tips by audience, and uses neutral title in discreetMode | both | pending | pending | adapted: qr_details_test role prompts and expansion; discreet hides Guide |
| 83 | src/tests/IntimacyGuide.test.tsx | renders in PartnerPreview only when sharing is enabled and keeps PartnerPreview isolated | pending | pending | pending | pending |
| 84 | src/tests/IntimacyGuide.test.tsx | renders in TabPartner and updates dynamically across phases in TabDetails | pending | pending | pending | pending |
| 85 | src/tests/LongDistancePair.test.ts | estimates menstrual, follicular, ovulation, and luteal phases for future dates | owner | pending | pending | partial / planning: trip |
| 86 | src/tests/LongDistancePair.test.ts | returns unknown phase safely when history is empty or all cycles are excluded | owner | pending | pending | partial / no forecast |
| 87 | src/tests/LongDistancePair.test.ts | computes local calendar day deltas and enforces max 3 dates | both | pending | pending | planning: dates and local counters |
| 88 | src/tests/LongDistancePair.test.ts | serializes and parses all 4 preset reactions and rejects malformed payloads | partner | pending | pending | adapted / text-only share |
| 89 | src/tests/LongDistancePair.test.ts | encrypts/decrypts feedback envelope and sends via SyncTransport or local fallback | pending | pending | pending | pending |
| 90 | src/tests/LongDistancePair.test.ts | keeps PartnerPreview and PartnerSnapshot isolated from TripPlanner and private storage | both | pending | pending | planning: local dates excluded from QR |
| 91 | src/tests/MinimalistUi.test.tsx | computes Monday-Sunday week dates and toggles period days cleanly | owner | pending | pending | Calendar / calendar_signals_test + welcome_test |
| 92 | src/tests/MinimalistUi.test.tsx | renders top week strip on TabHome, hides full calendar by default, and toggles days in 1 tap | owner | pending | pending | Today, Calendar / accessibility_test and render_test |
| 93 | src/tests/MinimalistUi.test.tsx | collapses doctor report card by default in TabDetails and opens on toggle | pending | pending | pending | pending |
| 94 | src/tests/MinimalistUi.test.tsx | uses collapsible disclosure sections in Menu and TabPartner | pending | pending | pending | pending |
| 95 | src/tests/PairKeyAndAdvancedMode.test.tsx | persists and loads StorageKey.AdvancedMode | both | pending | pending | Journal.advanced legacy default and roundtrip / settings_page_test |
| 96 | src/tests/PairKeyAndAdvancedMode.test.tsx | hides technical terms in Menu and ManualSyncHelpModal by default, and reveals them when advancedMode is true | both | pending | pending | adapted: WebDAV on demand; privacy disclosures always visible |
| 97 | src/tests/PairKeyAndAdvancedMode.test.tsx | renders QR and plain code in PairKeyModal, copies code, and saves both cpair1 and cpair-invite codes | pending | pending | pending | pending |
| 98 | src/tests/PairKeyAndAdvancedMode.test.tsx | shows QR toggle on Google Drive main screen in basic mode and reveals fingerprint + WebDAV in advanced mode | pending | pending | pending | pending |
| 99 | src/tests/PairKeyAndAdvancedMode.test.tsx | handles decodeQrFromImageFile when BarcodeDetector is absent or present | pending | pending | pending | pending |
| 100 | src/tests/PartnerCommunicationGuide.test.ts | computes allowlist summary without leaking URLs, tokens, or pairing keys | pending | pending | pending | pending |
| 101 | src/tests/PartnerCommunicationGuide.test.ts | has non-empty Russian translations and avoids medical diagnoses, drugs, or contraception claims | pending | pending | pending | pending |
| 102 | src/tests/PartnerCommunicationGuide.test.ts | validates public resource URLs and preserves Android GinJavaBridge `this` receiver | pending | pending | pending | pending |
| 103 | src/tests/PartnerGamification.test.tsx | deduplicates daily care actions per date, awards points across days, and unlocks achievements | partner | pending | pending | adapted: 1 credit per day, 2 new cards per milestone, no scores / care_collection_test |
| 104 | src/tests/PartnerGamification.test.tsx | computes all 5 level thresholds and awards quiz points once without penalty | partner | pending | pending | adapted: 6 milestones, unique reflections count on advance; no penalties |
| 105 | src/tests/PartnerGamification.test.tsx | normalizes untrusted inputs and persists StorageKey.PartnerCareProgress | both | pending | pending | partial: bounded collection, ID filtering, persistence and backup / care_collection_test |
| 106 | src/tests/PartnerGamification.test.tsx | supports logging daily actions, answering quiz questions, viewing achievements, and uses Collapse instead of Hide | partner | pending | pending | CarePath, CareHub, IdeaLibrary / details_test + cycle_profile_test + care_collection_test |
| 107 | src/tests/PartnerGamification.test.tsx | renders in PartnerPreview when sharing is enabled, renders in TabPartner, and keeps PartnerPreview isolated | pending | pending | pending | pending |
| 108 | src/tests/PublishAuditLog.test.ts | records only metadata and disclosed field keys without health values or keys | both | pending | pending | sync_test: pause and redacted history |
| 109 | src/tests/PublishAuditLog.test.ts | extracts empty disclosed fields when sharing is disabled | pending | pending | pending | pending |
| 110 | src/tests/PublishAuditLog.test.ts | caps the audit log to the latest 20 entries | both | pending | pending | lib/sync.dart: 20 per pairing |
| 111 | src/tests/PublishAuditLog.test.ts | strips unknown fields and rejects invalid entries during normalization | pending | pending | pending | pending |
| 112 | src/tests/PublishAuditLog.test.ts | persists, reads, and clears audit log in Storage | both | pending | pending | partial / stored in vault until disconnect |
| 113 | src/tests/RelayTransport.test.ts | derives a stable topic that does not contain the key | both | pending | pending | lib/sync_wire.dart: v1 topic |
| 114 | src/tests/RelayTransport.test.ts | parses the latest message from ntfy NDJSON | partner | pending | pending | sync_test: NDJSON |
| 115 | src/tests/RelayTransport.test.ts | uploads ciphertext via POST and downloads latest | both | pending | pending | sync_test: relay round trip |
| 116 | src/tests/RoleOnboarding.test.tsx | shows setup guide for owner and completes with owner role | owner | pending | pending | welcome_test, flow_test / start offline, practice and replay |
| 117 | src/tests/RoleOnboarding.test.tsx | offers external import for owner and passes openExternalImport option | owner | pending | pending | welcome_test / transfer opens before choosing file |
| 118 | src/tests/RoleOnboarding.test.tsx | shows setup guide for partner and supports opening sync | partner | pending | pending | welcome_test / optional Android setup without connection |
| 119 | src/tests/SymptomTracking.test.tsx | validates dates, clamps temperature, normalizes state, and prunes beyond 120 days | owner | pending | pending | partial / reject instead of clamp |
| 120 | src/tests/SymptomTracking.test.tsx | toggles categories, updates/clears fields, and keeps symptom entries isolated from PartnerSnapshot | owner | pending | pending | partial / features: Private journal |
| 121 | src/tests/SymptomTracking.test.tsx | persists and loads symptomTracking via storage | owner | pending | pending | features: Private journal |
| 122 | src/tests/SymptomTracking.test.tsx | supports one-tap selection with progressive filled segments and second-tap clear | owner | pending | pending | diary_actions_test, CAPTURE entry |
| 123 | src/tests/SymptomTracking.test.tsx | expands all 8 categories and logs temperature, cervical mucus, cervix, sex, and note in one tap | owner | pending | pending | adapted: quick 3 / full 12, grouped intimate fields, explicit save / diary_actions_test.dart |
| 124 | src/tests/SymptomTracking.test.tsx | allows toggling tracking categories inline and in Menu Settings | owner | pending | pending | EntryPage and settings / diary_actions_test |
| 125 | src/tests/TabPartner.test.tsx | renders setup instructions when partner sharing is not configured | pending | pending | pending | pending |
| 126 | src/tests/TabPartner.test.tsx | renders WHO communication guide, privacy/revocation controls, and official resources when sync is configured | both | pending | pending | adapted: ConversationPage available offline, revoke via ConnectionPage; external open tested with mock |
| 127 | src/tests/WhoGuidance.test.ts | evaluates empty, single-cycle, regular, and out-of-range synthetic cycles | owner | pending | pending | benchmarks_test: empty, single, regular, edge, outside, exclusions |
| 128 | src/tests/WhoGuidance.test.ts | has non-empty Russian translations for all WHO guidance keys and avoids forbidden medical claims | owner | pending | pending | adapted: NHS/FIGO/ACOG wording, not a diagnosis; benchmarks_test |
| 129 | src/tests/App.test.tsx | renders without crashing and uses full-screen settings tab instead of ion-menu | both | pending | pending | settings_page_test and navigation_test / dedicated route |
| 130 | src/tests/App.test.tsx | renders partner bottom navigation buttons in partner mode | pending | pending | pending | pending |
| 131 | src/tests/App.test.tsx | hydrates once without duplicate getUnsafe.cycles and unlocks PIN cleanly | pending | pending | pending | pending |
| 132 | src/tests/App.test.tsx | applies status bar meta tags accurately for all four themes | pending | pending | pending | pending |
| 133 | src/tests/App.test.tsx | applies pink default theme for owner mode and blue default theme for partner mode | pending | pending | pending | pending |
| 134 | src/tests/App.test.tsx | triggers external import flow instead of menuController when onboarding requests openExternalImport | pending | pending | pending | pending |
| 135 | src/tests/AppVersion.test.ts | There are no new version | pending | pending | pending | pending |
| 136 | src/tests/AppVersion.test.ts | New version available | pending | pending | pending | pending |
| 137 | src/tests/AppVersion.test.ts | Web version | pending | pending | pending | pending |
| 138 | src/tests/AppVersion.test.ts | Web version on Android | pending | pending | pending | pending |
| 139 | src/tests/AppVersion.test.ts | Web version on Desktop | pending | pending | pending | pending |
| 140 | src/tests/AppVersion.test.ts | Empty assets list | pending | pending | pending | pending |
| 141 | src/tests/AppVersion.test.ts | Download latest release | pending | pending | pending | pending |
| 142 | src/tests/AppVersion.test.ts | Open Github page on desktop | pending | pending | pending | pending |
| 143 | src/tests/AppVersion.test.ts | Open Github page on android | pending | pending | pending | pending |
| 144 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 145 | src/tests/CalculationLogic.test.ts | a few days before ovulation | pending | pending | pending | pending |
| 146 | src/tests/CalculationLogic.test.ts | ovulation is tomorrow | pending | pending | pending | pending |
| 147 | src/tests/CalculationLogic.test.ts | ovulation is today | pending | pending | pending | pending |
| 148 | src/tests/CalculationLogic.test.ts | if ovulation is possible | pending | pending | pending | pending |
| 149 | src/tests/CalculationLogic.test.ts | ovulation is finished | pending | pending | pending | pending |
| 150 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 151 | src/tests/CalculationLogic.test.ts | pregnancy chance is high | pending | pending | pending | pending |
| 152 | src/tests/CalculationLogic.test.ts | pregnancy chance is low | pending | pending | pending | pending |
| 153 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 154 | src/tests/CalculationLogic.test.ts | middle of the cycle | pending | pending | pending | pending |
| 155 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 156 | src/tests/CalculationLogic.test.ts | only one item in the cycles array | pending | pending | pending | pending |
| 157 | src/tests/CalculationLogic.test.ts | more than one item in the cycles array | pending | pending | pending | pending |
| 158 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 159 | src/tests/CalculationLogic.test.ts | only one item in the cycles array | pending | pending | pending | pending |
| 160 | src/tests/CalculationLogic.test.ts | more than one item in the cycles array | pending | pending | pending | pending |
| 161 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 162 | src/tests/CalculationLogic.test.ts | period in the few days | pending | pending | pending | pending |
| 163 | src/tests/CalculationLogic.test.ts | period in 1 Day | pending | pending | pending | pending |
| 164 | src/tests/CalculationLogic.test.ts | period is today | pending | pending | pending | pending |
| 165 | src/tests/CalculationLogic.test.ts | cycles length is one and period is today | pending | pending | pending | pending |
| 166 | src/tests/CalculationLogic.test.ts | delay 1 day | pending | pending | pending | pending |
| 167 | src/tests/CalculationLogic.test.ts | delay a few days | pending | pending | pending | pending |
| 168 | src/tests/CalculationLogic.test.ts | cycles length is one and delay a few days | pending | pending | pending | pending |
| 169 | src/tests/CalculationLogic.test.ts | today is one of the days of period | pending | pending | pending | pending |
| 170 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 171 | src/tests/CalculationLogic.test.ts | cycle phase is menstrual | pending | pending | pending | pending |
| 172 | src/tests/CalculationLogic.test.ts | cycle phase is follicular | pending | pending | pending | pending |
| 173 | src/tests/CalculationLogic.test.ts | cycle phase is ovulation | pending | pending | pending | pending |
| 174 | src/tests/CalculationLogic.test.ts | cycle phase is luteal | pending | pending | pending | pending |
| 175 | src/tests/CalculationLogic.test.ts | periodDays array is empty | pending | pending | pending | pending |
| 176 | src/tests/CalculationLogic.test.ts | periodDays array has a clear ranges | pending | pending | pending | pending |
| 177 | src/tests/CalculationLogic.test.ts | periodDays array has not a clear ranges | pending | pending | pending | pending |
| 178 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 179 | src/tests/CalculationLogic.test.ts | cycles array has a few items | pending | pending | pending | pending |
| 180 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 181 | src/tests/CalculationLogic.test.ts | cycles array has a few items | pending | pending | pending | pending |
| 182 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 183 | src/tests/CalculationLogic.test.ts | now is menstrual phase items and checking 2th day of period | pending | pending | pending | pending |
| 184 | src/tests/CalculationLogic.test.ts | now is menstrual phase items and checking 8th day of cycle | pending | pending | pending | pending |
| 185 | src/tests/CalculationLogic.test.ts | now is follicular phase items and checking not day of cycle less than now | pending | pending | pending | pending |
| 186 | src/tests/CalculationLogic.test.ts | now is follicular phase items and checking not day of cycle more than now | pending | pending | pending | pending |
| 187 | src/tests/CalculationLogic.test.ts | delay a few days and check date is less then the current date | pending | pending | pending | pending |
| 188 | src/tests/CalculationLogic.test.ts | delay a few days and check date is more then the current date | pending | pending | pending | pending |
| 189 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 190 | src/tests/CalculationLogic.test.ts | cycles array has a few items | pending | pending | pending | pending |
| 191 | src/tests/CalculationLogic.test.ts | delay a few days | pending | pending | pending | pending |
| 192 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 193 | src/tests/CalculationLogic.test.ts | cycles array has a few items | pending | pending | pending | pending |
| 194 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 195 | src/tests/CalculationLogic.test.ts | cycles array has a few items | pending | pending | pending | pending |
| 196 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 197 | src/tests/CalculationLogic.test.ts | cycles array has a few items | pending | pending | pending | pending |
| 198 | src/tests/CalculationLogic.test.ts | cycles array is empty | pending | pending | pending | pending |
| 199 | src/tests/CalculationLogic.test.ts | cycles array has 1 item | pending | pending | pending | pending |
| 200 | src/tests/CalculationLogic.test.ts | cycles array has a 6 items | pending | pending | pending | pending |
| 201 | src/tests/Config.test.ts | importConfig | pending | pending | pending | pending |
| 202 | src/tests/Config.test.ts | delegates file export to active FileShareAdapter | pending | pending | pending | pending |
| 203 | src/tests/Config.test.ts | Web | pending | pending | pending | pending |
| 204 | src/tests/ConfigBackupIntegrity.test.ts | accepts a valid peri.json config | pending | pending | pending | pending |
| 205 | src/tests/ConfigBackupIntegrity.test.ts | rejects corrupted JSON, unsupported version, invalid dates, and oversized files | pending | pending | pending | pending |
| 206 | src/tests/ConfigBackupIntegrity.test.ts | rolls back to previous state when storage write fails during atomic import | pending | pending | pending | pending |
| 207 | src/tests/CycleRing.test.tsx | renders normal cycle with current day, phase, forecast arc, and adaptive phase attribute | owner | pending | pending | partial / forecast arc, no adaptive palette |
| 208 | src/tests/CycleRing.test.tsx | renders empty state without progress or forecast arcs | owner | pending | pending | adapted / Ring and Today |
| 209 | src/tests/CycleRing.test.tsx | renders unknown phase even when forecast is missing | owner | pending | pending | adapted / Ring and Today |
| 210 | src/tests/CycleRing.test.tsx | makes the phase label a button that calls onPhaseClick | owner | pending | pending | details_test / phase guide |
| 211 | src/tests/CycleRing.test.tsx | does not render a button without onPhaseClick | pending | pending | pending | pending |
| 212 | src/tests/CycleRing.test.tsx | renders structured dial ticks for partner mode and soft halo for owner mode | pending | pending | pending | pending |
| 213 | src/tests/EnergyGuide.test.ts | calculates approximate resource level by cycle phase | owner | pending | pending | adapted / daily guidance |
| 214 | src/tests/EnergyGuide.test.ts | prioritizes manual dayStatus over calendar phase | owner | pending | pending | planning: manual status wins |
| 215 | src/tests/EnergyGuide.test.ts | handles empty / unknown phase state | owner | pending | pending | planning: empty history |
| 216 | src/tests/GoogleDriveTransport.test.ts | validates Google Drive file IDs strictly against path traversal and injection | pending | pending | pending | pending |
| 217 | src/tests/GoogleDriveTransport.test.ts | builds PKCE S256 authorization URL and exchanges code without client_secret | pending | pending | pending | pending |
| 218 | src/tests/GoogleDriveTransport.test.ts | runs full PartnerSnapshot -> PartnerEnvelope -> GoogleDriveTransport create, update, download, and delete | pending | pending | pending | pending |
| 219 | src/tests/GoogleDriveTransport.test.ts | automatically refreshes OAuth access token on HTTP 401 and retries once | pending | pending | pending | pending |
| 220 | src/tests/GoogleDriveTransport.test.ts | handles 401/403/404/429, oversized files, plaintext rejection, and zero console logging | pending | pending | pending | pending |
| 221 | src/tests/InfoModal.test.tsx | renders without crashing | pending | pending | pending | pending |
| 222 | src/tests/PartnerEnvelope.test.ts | generates pairing keys, roundtrips pairing codes, and rejects tampered codes | pending | pending | pending | pending |
| 223 | src/tests/PartnerEnvelope.test.ts | encrypts and decrypts PartnerSnapshot in { version: 1, alg: 'AES-256-GCM', iv, ciphertext } base64url format with unique 96-bit IVs | pair | pending | pending | features: Read original synthetic v1 |
| 224 | src/tests/PartnerEnvelope.test.ts | refuses to encrypt when sharing is disabled or no fields are selected | pending | pending | pending | pending |
| 225 | src/tests/PartnerEnvelope.test.ts | rejects wrong key, corrupted ciphertext, and malformed JSON without crashing | pair | pending | pending | partial / wrong key |
| 226 | src/tests/PartnerEnvelope.test.ts | invalidates the old key for newly encrypted snapshots after key rotation | pending | pending | pending | pending |
| 227 | src/tests/PartnerEnvelope.test.ts | forbids plaintext fallback and rejects unsupported versions, algorithms, and oversized files | pair | pending | pending | partial / no fallback |
| 228 | src/tests/PartnerEnvelope.test.ts | decrypts the shared Rust/TS v1 golden vector and validates its pairing code and invite | pair | pending | pending | partial / no invite parsing |
| 229 | src/tests/PartnerInvite.test.ts | serializes and validates a versioned read-only invite payload | pending | pending | pending | pending |
| 230 | src/tests/PartnerInvite.test.ts | rejects corrupted, unsupported, non-HTTPS, or invalid-key invite strings | pending | pending | pending | pending |
| 231 | src/tests/PartnerPreview.test.tsx | renders disabled state when sharing is off | pending | pending | pending | pending |
| 232 | src/tests/PartnerPreview.test.tsx | renders empty-fields state when sharing is enabled with no selected fields | both | pending | pending | preview disabled until selection |
| 233 | src/tests/PartnerPreview.test.tsx | renders unknown phase and missing prediction states | pending | pending | pending | pending |
| 234 | src/tests/PartnerPreview.test.tsx | renders known phase and next period window offline without network calls | both | pending | pending | offline snapshot / partner_summary.dart |
| 235 | src/tests/PartnerPreview.test.tsx | allows hiding a partner support card and hides partner cards when disabled | partner | pending | pending | adapted / Today, not sharing preview |
| 236 | src/tests/PartnerPreview.test.tsx | does not import owner storage, cycles context, or full cycle history | both | pending | pending | SharedSummary only accepts Snapshot |
| 237 | src/tests/PartnerPreview.test.tsx | renders partner sharing toggles off by default and shows preview button | both | pending | pending | SharePage / partner_summary_test |
| 238 | src/tests/PartnerPreview.test.tsx | opens step-by-step manual file transfer guide modal from Menu | pending | pending | pending | pending |
| 239 | src/tests/PartnerPreview.test.tsx | renders 'Создать секретный код пары' when pairing key is not set | pending | pending | pending | pending |
| 240 | src/tests/PartnerPreview.test.tsx | shows one-tap Google Drive sync by default and reveals WebDAV only in advanced settings | pending | pending | pending | pending |
| 241 | src/tests/PartnerPreview.test.tsx | performs one-tap Google Drive sync with auto-generated pairing key | pending | pending | pending | pending |
| 242 | src/tests/PartnerPreview.test.tsx | copies pairing code and shows QR + invite string when connecting partner in WebDAV advanced settings | pending | pending | pending | pending |
| 243 | src/tests/PartnerPreview.test.tsx | reveals invite string fallback when clipboard copy fails | pending | pending | pending | pending |
| 244 | src/tests/PartnerPreview.test.tsx | renders owner support card and calls hideSupportCard on click | owner | pending | pending | adapted / Today, not sharing preview |
| 245 | src/tests/PartnerPreview.test.tsx | renders Today for us card in PartnerPreview when dayStatus and careChecklist are shared | both | pending | pending | SharedSummary / status and request list |
| 246 | src/tests/PartnerPreview.test.tsx | renders Publication Audit Log modal in Menu and clears entries on button click | both | pending | pending | adapted / sync history clear with confirmation |
| 247 | src/tests/PartnerSnapshot.test.ts | keeps sharing disabled by default and omits cycle fields when everything is off | pending | pending | pending | pending |
| 248 | src/tests/PartnerSnapshot.test.ts | includes only nextPeriodWindow when only next period window sharing is enabled | pending | pending | pending | pending |
| 249 | src/tests/PartnerSnapshot.test.ts | includes only phase when only phase sharing is enabled | pending | pending | pending | pending |
| 250 | src/tests/PartnerSnapshot.test.ts | supports missing data, unknown phase, and missing prediction | pending | pending | pending | pending |
| 251 | src/tests/PartnerSnapshot.test.ts | does not mutate the source object or share nested object references | pending | pending | pending | pending |
| 252 | src/tests/PartnerSnapshot.test.ts | excludes private owner fields from the snapshot and serialized JSON | pending | pending | pending | pending |
| 253 | src/tests/PartnerSnapshot.test.ts | rejects unknown or missing schema versions during runtime validation | pending | pending | pending | pending |
| 254 | src/tests/PartnerSnapshot.test.ts | strips unknown input fields during runtime validation | pending | pending | pending | pending |
| 255 | src/tests/PartnerSnapshot.test.ts | validates calendar dates without UTC conversion and validates UTC publishedAt | pending | pending | pending | pending |
| 256 | src/tests/PartnerSnapshot.test.ts | does not log snapshot contents during build or validation | pending | pending | pending | pending |
| 257 | src/tests/PartnerSnapshot.test.ts | includes dayStatus and careChecklist only when shareDayStatusAndCare is enabled | pending | pending | pending | pending |
| 258 | src/tests/PartnerSnapshotAdapter.test.ts | keeps sharing disabled by default even when cycles exist | pending | pending | pending | pending |
| 259 | src/tests/PartnerSnapshotAdapter.test.ts | produces unknown phase and null prediction for empty cycle history | pending | pending | pending | pending |
| 260 | src/tests/PartnerSnapshotAdapter.test.ts | derives menstrual phase and next period window from synthetic cycles | pending | pending | pending | pending |
| 261 | src/tests/PartnerSnapshotAdapter.test.ts | derives follicular, ovulation, luteal, and unknown edge-case phases | pending | pending | pending | pending |
| 262 | src/tests/PhaseGuide.test.tsx | contains all 5 phases with non-empty localized keys and no forbidden medical terms | pending | pending | pending | pending |
| 263 | src/tests/PhaseGuide.test.tsx | renders PhaseGuideModal opened on the current phase with disclaimer | pending | pending | pending | pending |
| 264 | src/tests/PhaseGuide.test.tsx | renders PhaseGuideModal opened on pms phase with disclaimer | pending | pending | pending | pending |
| 265 | src/tests/PlatformBridge.test.ts | detects Tauri runtime when __TAURI_INTERNALS__ is present | pending | pending | pending | pending |
| 266 | src/tests/PlatformBridge.test.ts | routes Storage through swappable KeyValueStorageAdapter | pending | pending | pending | pending |
| 267 | src/tests/PlatformBridge.test.ts | routes haptics, notifications, fileShare, and lifecycle through injected adapters | pending | pending | pending | pending |
| 268 | src/tests/PlatformBridge.test.ts | defaults to tsCoreBridge and roundtrips snapshot, AEAD envelope, invite, and WebDAV URL | pending | pending | pending | pending |
| 269 | src/tests/PlatformBridge.test.ts | supports swapping CoreBridge runtime (e.g. for Tauri IPC in Phase 3) | pending | pending | pending | pending |
| 270 | src/tests/PlatformBridge.test.ts | maps Tauri IPC commands and errors cleanly via createTauriCoreBridge and initTauriPlatform | pending | pending | pending | pending |
| 271 | src/tests/PlatformBridge.test.ts | wires Tauri store, Android FileProvider share, and Android lifecycle events safely | pending | pending | pending | pending |
| 272 | src/tests/PlatformBridge.test.ts | migrates allowlisted keys from legacy CapacitorStorage once without overwriting newer Tauri data | pending | pending | pending | pending |
| 273 | src/tests/PlatformBridge.test.ts | invokes Android @JavascriptInterface legacy migration bound to the bridge object and survives bridge errors | pending | pending | pending | pending |
| 274 | src/tests/PlatformBridge.test.ts | supports 2nd-wave CoreBridge methods in both TS and Tauri IPC runtimes | pending | pending | pending | pending |
| 275 | src/tests/PrivacyLock.test.tsx | validates 4-digit PIN format and hashes with random salt without storing raw PIN | pending | pending | pending | pending |
| 276 | src/tests/PrivacyLock.test.tsx | shows discreet title when discreetMode is enabled and handles unlock/error | both | pending | pending | home_roles_test + features_test |
| 277 | src/tests/PrivacyLock.test.tsx | replaces PartnerPreview title with Personal calendar in discreet mode | partner | pending | pending | adapted: neutral title and no badge / home_roles_test |
| 278 | src/tests/PrivacyLock.test.tsx | supports entering, deleting, clearing, and auto-submitting on 4th PIN digit | pending | pending | pending | pending |
| 279 | src/tests/PrivacyLock.test.tsx | uses clear Russian terminology for neutral titles | pending | pending | pending | pending |
| 280 | src/tests/Storage.test.ts | setCycles | pending | pending | pending | pending |
| 281 | src/tests/Storage.test.ts | There are no cycles in storage | pending | pending | pending | pending |
| 282 | src/tests/Storage.test.ts | Storage has cycles | pending | pending | pending | pending |
| 283 | src/tests/Storage.test.ts | getCyclesUnsafe | pending | pending | pending | pending |
| 284 | src/tests/Storage.test.ts | setLanguage | pending | pending | pending | pending |
| 285 | src/tests/Storage.test.ts | There are no language in storage | pending | pending | pending | pending |
| 286 | src/tests/Storage.test.ts | Storage has language | pending | pending | pending | pending |
| 287 | src/tests/Storage.test.ts | getLanguageUnsafe | pending | pending | pending | pending |
| 288 | src/tests/Storage.test.ts | persists and reads normalized partnerSharingSettings | pending | pending | pending | pending |
| 289 | src/tests/Storage.test.ts | returns null from getUnsafe on missing or malformed JSON | pending | pending | pending | pending |
| 290 | src/tests/Storage.test.ts | persists and reads normalized supportCardPreferences | pending | pending | pending | pending |
| 291 | src/tests/Storage.test.ts | returns null from getUnsafe on missing or malformed JSON | pending | pending | pending | pending |
| 292 | src/tests/Storage.test.ts | persists and restores webDavOwnerConfig and importedPartnerSnapshot across restarts | pending | pending | pending | pending |
| 293 | src/tests/Storage.test.ts | persists partnerFeaturesEnabled with legacy localStorage fallback and defaults to true | owner | pending | pending | adapted: Journal.showPairTab defaults true on older Flutter data / home_roles_test |
| 294 | src/tests/Storage.test.ts | persists autoSyncEnabled and defaults to false | pending | pending | pending | pending |
| 295 | src/tests/SupportCards.test.ts | separates id, audience, conditions, and localization keys with unique IDs | both | pending | pending | adapted / 51 IDs, Russian only |
| 296 | src/tests/SupportCards.test.ts | keeps card copy neutral without medical, dosage, or mood/character claims | both | pending | pending | manual copy review / support_data.dart |
| 297 | src/tests/SupportCards.test.ts | filters cards by audience, phase, and nextPeriodWindow conditions | both | pending | pending | support_cards_test / support_data.dart |
| 298 | src/tests/SupportCards.test.ts | respects explicit user preferences for hiding cards and disabling audiences | both | pending | pending | support_cards_test / support_data.dart |
| 299 | src/tests/SupportCards.test.ts | rotates visible cards by dateKey and manual offset | both | pending | pending | support_cards_test / support_data.dart |
| 300 | src/tests/SupportCards.test.ts | normalizes untrusted support card preferences safely | both | pending | pending | support_cards_test / support_data.dart |
| 301 | src/tests/SyncGoogleDrive.test.ts | creates snapshot.enc.json when fileId is empty, then updates same fileId and downloads it | pending | pending | pending | pending |
| 302 | src/tests/SyncGoogleDrive.test.ts | tests connection with and without fileId, and treats trashed files as NOT_FOUND | pending | pending | pending | pending |
| 303 | src/tests/SyncGoogleDrive.test.ts | refreshes expired token on HTTP 401 without client_secret and retries once | pending | pending | pending | pending |
| 304 | src/tests/SyncGoogleDrive.test.ts | handles 401 without refresh token, failed refresh, locally expired token, and 403/404/429/5xx | pending | pending | pending | pending |
| 305 | src/tests/SyncGoogleDrive.test.ts | handles offline state, network failures, timeouts, fileId validation, and size limits | pending | pending | pending | pending |
| 306 | src/tests/SyncGoogleDrive.test.ts | uses PKCE S256 with drive.file scope and zero client_secret | pending | pending | pending | pending |
| 307 | src/tests/SyncWebDav.test.ts | resolves directory URL to snapshot.enc.json and enforces HTTPS | both | pending | pending | sync_test: directory, HTTPS |
| 308 | src/tests/SyncWebDav.test.ts | performs uploadSnapshot, downloadSnapshot, and testConnection | both | pending | pending | partial / upload + download |
| 309 | src/tests/SyncWebDav.test.ts | maps 401, 403, 404, 409, 5xx, and network timeout without logging credentials | both | pending | pending | partial / error states |
| 310 | src/tests/TabDetails.test.tsx | renders without crashing with default contexts | pending | pending | pending | pending |
| 311 | src/tests/TabDetails.test.tsx | switches across Cycle, Phases, WHO guidelines, and Support sections | pending | pending | pending | pending |
| 312 | src/tests/TabDetails.test.tsx | shows shared privacy badge in Support panel when partner care sharing is enabled | pending | pending | pending | pending |
| 313 | src/tests/TabDetails.test.tsx | renders exclude-from-prediction toggles and updates cycle exclusion state | owner | pending | pending | benchmarks_test: history toggles, older cycles folded |
| 314 | src/tests/TabDetails.test.tsx | shows empty/fallback state when all cycles are excluded from prediction | pending | pending | pending | pending |
| 315 | src/tests/TabDetails.test.tsx | renders prediction insights card with high confidence for regular cycles | pending | pending | pending | pending |
| 316 | src/tests/TabHome.test.tsx | renders without crashing | pending | pending | pending | pending |
| 317 | src/tests/WarmMessages.test.ts | shows a warm message only on low_energy or stomach_ache days | owner | pending | pending | today.dart: optional messages |
| 318 | src/tests/WarmMessages.test.ts | normalizes custom warm messages safely | owner | pending | pending | support_data.dart / cleanNotes |
| 319 | src/tests/WarmMessages.test.ts | schedules 3 reminders (including 2 days before) and does not throw in web environment | owner | adapted | reminder_test.dart | daily.dart / Daily.kt: one neutral reminder 0-3 days before, re-armed for up to 6 forecast dates |
| 320 | src/tests/WebDavTransport.test.ts | enforces HTTPS-only URLs and rejects credentials embedded in URL | both | pending | pending | sync_test: no embedded credentials |
| 321 | src/tests/WebDavTransport.test.ts | uploads encrypted snapshot from owner and decrypts on second partner device | both | pending | pending | sync_test: independent states, fake transport |
| 322 | src/tests/WebDavTransport.test.ts | maps HTTP 401, 403, 404, redirect downgrade, oversized responses, and TLS/network errors | both | pending | pending | partial / redirect disabled, auth and size limits |
| 323 | src/tests/WebDavTransport.test.ts | supports remote DELETE and blocks revoked partner keys on rotated uploads | pending | pending | pending | pending |
| 324 | src/tests/WebDavTransport.test.ts | never calls console logging during upload or download failures | pending | pending | pending | pending |
| 325 | src/tests/WelcomeModal.test.tsx | renders without crashing | pending | pending | pending | pending |
| 326 | src/tests/datetime.test.ts | Show day before month on specific language | pending | pending | pending | pending |
| 327 | src/tests/translation.test.ts | Change translation | pending | pending | pending | pending |
| 328 | src/tests/translation.test.ts | Initializes with lazy locale bundle and dynamically loads new language on switch | pending | pending | pending | pending |
