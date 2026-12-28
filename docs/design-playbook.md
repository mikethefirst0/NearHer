# NearHer — Design & Tactile Playbook

Goal: calm, premium, "alive" UI where every gesture has visual + haptic response.
Current state: Material 3 defaults (`lib/style.dart`), `MaterialPageRoute` everywhere, no haptics, almost no motion (only `lib/calendar.dart`).

## 1. Foundation (do first, biggest payoff)
- **Design tokens** in `lib/style.dart`: spacing scale 4/8/12/16/24/32, radii 12/20/28, elevation via tonal surfaces (not shadows), 3 motion durations (150/250/400 ms) + curves (`Curves.easeOutCubic`, `Easing.emphasizedDecelerate`).
- **Palette**: warm, low-saturation brand seed (rose/terracotta), `DynamicSchemeVariant.fidelity`; surfaces from `surfaceContainerLow..Highest` for depth. Cycle phases get their own soft accent hues (menstrual / follicular / ovulation / luteal) — the app's visual signature.
- **Typography**: one characterful display font (e.g. Fraunces / Manrope via bundled assets, offline) for headlines and big numbers; tabular figures for dates and ferritin values. Clear hierarchy: 1 hero number per screen.
- **No AI-slop**: no gradient text, glows, emoji labels, uppercase tracked captions, uniform card grids.

## 2. Tactility (haptics map)
Central helper `lib/feel.dart` → `Feel.tap/select/success/warning/heavy` (wraps `HapticFeedback`, respects a settings toggle).
| Event | Haptic |
|---|---|
| Button / tile tap | `selectionClick` |
| Calendar day / chip / segmented change | `selectionClick` |
| Slider or wheel step (symptom 0–3, dates) | `selectionClick` per step |
| Save entry / mark period | `mediumImpact` + success animation |
| Destructive confirm, red-flag banner | `heavyImpact` |
| Long-press context | `lightImpact` on threshold |

## 3. Motion (every touch answers)
- **Press-scale**: reusable `Pressable` widget — scale 0.97 + tonal overlay on pointer down, spring back (`SpringSimulation`) on up. Apply to all cards/tiles.
- **Shared-axis / container-transform** transitions instead of `MaterialPageRoute` (package `animations`): card → detail opens from the card.
- **Hero** for the cycle ring / ferritin number between dashboard and detail.
- **Number tickers**: `TweenAnimationBuilder` for day counter, ferritin value, weekly stats.
- **Cycle ring**: `CustomPainter` with animated sweep on open, phase glow breathing slowly (≥4 s, subtle).
- **Staggered entrance** of list items (40 ms step, fade + 8 px slide), only on first show.
- **Implicit animations** for state changes: `AnimatedSwitcher`, `AnimatedSize`, `AnimatedContainer` — no hard jumps.
- **Gestures**: swipe between months, swipe-to-delete with undo snackbar, pull-to-refresh with custom indicator, draggable bottom sheets with snap points.
- **Respect** `MediaQuery.disableAnimations` (reduce motion) and haptics toggle.

## 4. Delight moments (sparingly)
- Logging the period start: ring fills + soft particle bloom (Lottie/Rive, offline asset).
- Ferritin back in comfort zone: gentle confetti-free "glow pulse" + success haptic.
- Empty states with an illustration + one clear action, not plain text.
- Skeleton shimmer instead of spinners.

## 5. Quality bar
- Touch targets ≥ 48 dp, text scale 200 % without clipping, contrast ≥ 4.5:1.
- 60/120 fps: `RepaintBoundary` around ring/charts, no rebuilds of whole tree on tick.
- Dark theme designed, not inverted (warm near-black, not pure #000).

## Rollout order (atomic commits)
1. Tokens + palette + fonts (`style.dart`).
2. `feel.dart` haptics + `Pressable`; apply to nav, tiles, calendar.
3. Page transitions (`animations`) + Hero for ring/ferritin.
4. Cycle ring painter + number tickers.
5. Gestures (month swipe, swipe-to-delete+undo).
6. Delight moments + empty/skeleton states.
Verify each: `flutter analyze --no-pub`, `flutter test --no-pub`, arm64 APK build, manual check on device with reduce-motion on/off.
