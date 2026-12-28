# Storage

Design only, not an executed migration. Preview reads synthetic cycle fixtures only. Validate every key before committing an atomic import. Preserve v1 and pending changes separately for rollback.

| ID | Key | Target | Validation | Rollback |
|---|---|---|---|---|
| 1 | cycles | cycles | ISO date, length, exclusion, count, overlap | retain v1 until verified |
| 2 | language | preferences | locale code, fallback RU without overwriting | retain v1 until verified |
| 3 | theme | preferences | map old enum, preserve unknown original | retain v1 until verified |
| 4 | isNotificationEnabled | notifications | permission check before scheduling | retain v1 until verified |
| 5 | lastNotificationId | notifications | cancel duplicates only after commit | retain v1 until verified |
| 6 | maxNumberOfDisplayedCycles | cycle_profile | positive history limit | retain v1 until verified |
| 7 | partnerSharingSettings | permissions | allowlist off until confirmed | retain v1 until verified |
| 8 | supportCardPreferences | support | hidden IDs and categories | retain v1 until verified |
| 9 | webDavOwnerConfig | vault.owner.webdav | endpoint and secret references only | retain vault; no plaintext |
| 10 | webDavPartnerConfig | vault.partner.webdav | no owner credentials | retain vault; no plaintext |
| 11 | googleDriveOwnerConfig | vault.owner.drive | renew or reconnect without logs | retain vault; no plaintext |
| 12 | googleDrivePartnerConfig | vault.partner.drive | read access only | retain vault; no plaintext |
| 13 | syncTransport | sync | explicit transport, no relay fallback | retain v1 until verified |
| 14 | partnerEncryptionKey | vault.pair | fingerprint and v1 interop, never export | retain vault; no plaintext |
| 15 | importedPartnerSnapshot | snapshot | schema, timestamp, allowlist, revocation | retain v1 until verified |
| 16 | ownerDayStatus | journal | date and mood enum, no inferred history | retain v1 until verified |
| 17 | ownerCareChecklist | journal | date and allowed care IDs | retain v1 until verified |
| 18 | adaptivePhaseTheme | preferences | boolean | retain v1 until verified |
| 19 | privacyLockConfig | vault.lock | verify old PIN before showing journal | retain vault; no plaintext |
| 20 | discreetMode | preferences | no sensitive text on lock screen | retain v1 until verified |
| 21 | warmMessages | messages | order, private text, hidden state | retain v1 until verified |
| 22 | lastBackupAt | backup | ISO date, no claim of full backup | retain v1 until verified |
| 23 | energyGuideEnabled | preferences | boolean | retain v1 until verified |
| 24 | appRole | preferences | owner or partner, no implicit switch | retain v1 until verified |
| 25 | publishAuditLog | audit | metadata only, no payload | retain v1 until verified |
| 26 | dailyHabits | habits | IDs, dates, completion by local day | retain v1 until verified |
| 27 | pairSharedDates | pair_dates | IDs, dates, repeated dates | retain v1 until verified |
| 28 | partnerQuietReaction | reactions | timestamp and valid enum | retain v1 until verified |
| 29 | materialYouEnabled | preferences | Android capability detection | retain v1 until verified |
| 30 | cycleProfileSettings | cycle_profile | limits, pause, fertility opt-in, manual mode | retain v1 until verified |
| 31 | symptomTracking | symptoms | date, units, severity, missing values | retain v1 until verified |
| 32 | advancedMode | preferences | boolean | retain v1 until verified |
| 33 | partnerCareProgress | care_path | action IDs, quiz progress, no duplicate awards | retain v1 until verified |
| 34 | partnerFeaturesEnabled | preferences | preserve disabled state | retain v1 until verified |
| 35 | autoSyncEnabled | sync | require fresh confirmation before network | retain v1 until verified |
