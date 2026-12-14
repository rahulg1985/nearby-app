# UI/UX Competitor Audit — Nearby (social discovery) V1 → V2 upgrade plan

Date: 2026-12-11. Scope: research + audit only, no code changes.
Directive (Rahul): best UI and animated controls, compare with competitors before concluding, best user experience or the market is hard to capture.
Sources: App Store listings/descriptions and web research Dec 11, 2026 (search-index evidence; competitor animation details are as advertised/shown, not hands-on), plus line-level audit of `lib/` in this repo.

---

## 1. Competitor UI research

### WaveHi — closest twin (GPS, social/dating/networking)
- Visual/discovery: list/card discovery of people "within eyesight"; profile switching Social/Dating/Networking; Available/Busy status. No radar, no map-first identity, no Bluetooth.
- Advertised polish: "AI Match Insights" (compatibility score, shared-interest highlights, conversation starter), visibility toggle, persistent chat. Weekly updates, premium $4.99/mo. Only ~3 App Store ratings — tiny, unproven.
- UX lesson: their score + conversation starter is the hook they lead with. Ours (rarity score + shared-tag explanation) is more explainable, but we have no conversation starter in chat — they do. **Gap.**
- Weakness to exploit: dating mode mixed in (trust/vibe problem), generic AI score, no in-room detection, no event mode.

### Aroundly: Proximity Networking — professional/events
- Visual/discovery: event check-in → "room map" with approximate distance, attendees ranked by fit, "open to" tags (mentoring/hiring/investing), AI icebreakers, Near Me + Active listing outside events, host ticketing/analytics.
- Polish: strong event-night narrative ("before the room empties"), connection timeline with context, premium unlimited connections.
- UX lesson: context is saved with every connection ("where you met") and icebreakers are first-class. Our chat opens blank. **Gap: icebreaker + meet-context.**
- Weakness: professional-only, GPS-only (no Bluetooth), heavier host/ticketing complexity.

### around — Bluetooth-only venue discovery
- Visual/discovery: AirDrop-like Bluetooth list at bars/clubs/events; profile in seconds (age + photo); request → accept → exchange socials/phone; History of crossed paths. "No GPS, no location tracking."
- Polish: faster background Bluetooth detection claimed; push + haptic on messages.
- UX lesson: the AirDrop mental model is instantly understood — our radar should feel that effortless. History/crossed-paths is a retention surface we lack.
- Weakness: no matching/scoring, no GPS wide net, contact-exchange only (no in-app chat/match moment).

### NEAR — crossed-paths daily Batch
- Visual/discovery: no map, no feed. Once every 24h a "Batch" unlocks: everyone whose path crossed yours, new faces first, regulars below. Rolls (24h photo/video tied to place), Quo status (Instagram-notes style), mutual Pins, socials reveal.
- Polish: ritual design — scarcity + daily unlock creates a habit loop; privacy copy is excellent (~100m coarsening, opt-in discovery, no follower counts). Onboarding: Apple/email, name, photo, one social — seconds.
- UX lesson: **ritual + reveal animation** is their whole retention engine. We are real-time only; when nobody is around *right now*, we have nothing to show. A daily digest/reveal is the strongest anti-empty-state pattern in this category. **Gap (biggest structural one).**
- Weakness: no real-time "in this room" moment, no professional matching, no score.

### NBRLY — NYC friendship, activity-first
- Visual/discovery: people + activities nearby, "available now" framing, interest/activity tags (run clubs, live music), quick chat → meet ASAP. No swiping.
- Polish: warm, plain-language, friendship-first copy; reviews praise "doesn't feel awkward or forced."
- UX lesson: **activity/intent framing** ("grab coffee", "join a run") beats abstract profiles. Our goals tags exist but aren't surfaced as intent on cards/radar. **Gap: intent chips.**
- Weakness: single-city, no Bluetooth, no score, no events-by-code.

### Ping Friends — venue check-in
- Visual/discovery: real-time people map per venue (café/campus/coworking), one-tap + auto check-in/out, limited daily Pings (scarcity), disappearing encrypted chat with countdown, visibility tiers (everyone/friends/nobody), location precision tiers.
- Polish: scarcity mechanic (limited pings = high signal), auto check-in removes friction, privacy tiers are granular and legible.
- UX lesson: **scarcity makes the wave meaningful**; auto-presence removes the "remember to turn it on" failure. Our waves are unlimited and visibility is fully manual. **Gap: consider daily wave budget + smart visibility reminders/auto-off already exists, auto-on at saved places later.**
- Weakness: venue-bound, tiny (v0.3.1), no matching score, no professional mode.

### Best-in-class references (animation/micro-interaction bar)
- **Bumble BFF**: polished swipe cards, verification trust cues, prompts; but research consistently finds BFF "feels like dating" — swipe = romantic yes/no. Validates our no-swipe, wave-based, radar/list choice. Onboarding: one prompt per screen, high-contrast Next; permission asks without context are its known flaw — our priming screens already beat that.
- **Hinge**: personality-first prompts interspersed with photos; likes on prompts 47% more likely to lead to a date than photo likes (Hinge 2024 data); most-copied profile innovation of the last 5 years. Lesson: **one prompt on the profile card** ("Ask me about…", "Best coffee near here?") gives the wave a reason and chat a first line. We have bio + tags only. **Gap.**
- **Tinder/Bumble match moment**: celebration animation is a proven dopamine/retention trigger; icebreaker prompts reduce blank-chat anxiety. Our match screen is static (see §2). **Gap.**
- **AirDrop / Find My**: radar/sonar with pulsing rings, avatars that pop in with spring scale, proximity conveyed by size/pulse — the feel our radar should match. People appearing should *arrive* (scale+fade+ring ripple), not just exist.
- **Snapchat Map / NEAR Rolls**: ephemeral place-tied content gives a reason to open the app when no people are visible.

### Category-wide review complaints to avoid
Empty discovery ("no one around" — happn's top complaint), bots/fake profiles, paywall-gated basics (Wave gems/VIP resentment), bans/verification friction, battery drain from background location. Our design already answers several (distance bands, time-boxed visibility, $0/free, event density); empty-state and photo/verification are the exposed ones.

---

## 2. Audit of our V1 UI (code-level)

What exists today (verified in `lib/`):
- **Discovery radar** (`features/discovery.dart`): 6s sonar sweep (SweepGradient, 60° wedge, alpha 0→0.22), 5 static band rings, avatars placed at deterministic decorative angles, score chip under each avatar, BLE ring on avatar, live count in AppBar, Radar/List `SegmentedButton`, filters sheet, skeleton list, invisible + empty states with recovery actions. Reduce Motion: sweep disabled (static painter).
- **Score ring** (`widgets/components.dart`): 700ms easeOut TweenAnimationBuilder, ring + number + "match" label, semantics label. Good.
- **Wave button**: AnimatedSwitcher 300ms scale morph Wave 👋 → Waved ✓/Matched ✓, light haptic on tap. Good start; no particle/ripple, no hand-wave motion.
- **Visibility pill**: always-visible above tab bar, glow shadow when visible, countdown label, ghost mode. Static — no breathing/pulse, countdown updates only every 20s tick.
- **Profile card**: bottom sheet, avatar 72 + verified + band pill + score ring + shared-tag line + chips + expanded wave button + trust copy. No photo area (initial avatars), no prompt, no entrance stagger, no shared-element transition from radar avatar.
- **Match moment**: static screen — headline, two avatars + heart icon, shared chips, Start chat/Keep browsing; heavy haptic on open. **No celebration animation at all** (no confetti, no avatar convergence, no ring burst). This is the single most under-built emotional moment vs the category bar.
- **Onboarding**: 5 steps, progress dots, AnimatedSwitcher 300ms between steps, permission priming. Solid; no animated progress bar fill, no tag-chip pop/selection physics, no radar preview payoff at the end.
- **Chat**: ListView + bubbles, animateTo bottom 250ms easeOut on send. No bubble entrance animation, no typing indicator, no icebreaker chips, no shared-context header ("You both waved at… / share cricket + same college").
- **Navigation**: `IndexedStack` + Material `NavigationBar` — tab switches are instant cuts, no fade/slide; page pushes are default MaterialPageRoute. No Hero/shared elements anywhere (grep: zero `Hero(`).
- **Haptics**: exactly two call sites (wave lightImpact, match heavyImpact). No selection haptics on tabs/chips/toggles, no success pattern.
- **Skeleton**: static grey blocks, no shimmer.
- **Pull-to-refresh**: none (AppBar refresh icon only).
- **Theme**: violet #7C5CFF dark-first tokens, light tokens exist, system font, ≥44/48pt targets, semantics labels throughout — genuinely good foundation.
- **Golden tests**: one components golden; it renders tofu boxes for text (test font), and there are **no full-screen goldens** — visual regressions on real screens would not be caught.

Where it feels static/generic vs competitors: match moment (static), radar avatars (no arrival/departure life, no pulse on BLE people, sweep doesn't "ping" people as it passes), tab/page transitions (cuts), chat (blank open, no life), skeleton (dead grey), pill (no breathing), list cards (no entrance stagger). The bones and trust design lead the category; the *motion layer* is V1-minimal.

---

## 3. Gap analysis

| Dimension | Us (V1) | Best competitor | Gap severity |
|---|---|---|---|
| Discovery identity (radar+BLE+GPS) | Radar, bands, in-room ring — unique combo | around (BLE only) / WaveHi (GPS list) | **We lead** |
| Match score explainability | Rarity score + shared tags | WaveHi generic AI score | **We lead** |
| Privacy/trust UX | Time-boxed visibility, ghost, bands, pill | NEAR/Ping tiers | **We lead/tied** |
| Professional+social, no dating | Yes | WaveHi mixes dating; Aroundly pro-only | **We lead** |
| Event cold-start | Join code, ranked attendees | Aroundly ticketing+analytics | Medium (theirs richer; ours lighter) |
| Match celebration | Static screen + 1 haptic | Tinder/Bumble confetti moment | **High** |
| Photos on profiles | Initial avatars only | Everyone | **High** (trust + appeal; known V1 limit) |
| Profile prompt/personality | Bio + tags | Hinge prompts | **High** |
| Chat first-line help | Blank chat | WaveHi/Aroundly icebreakers | **High** |
| Empty-discovery retention | Empty state + widen radius | NEAR daily Batch ritual | **High** |
| Radar life (arrival, pulse, sweep-ping) | Sweep only; avatars static | AirDrop/Find My feel | Medium-High |
| Intent/activity framing | Goals tags buried | NBRLY activities | Medium |
| Wave scarcity/signal | Unlimited waves | Ping limited pings | Medium |
| Transitions/shared elements | Cuts + default routes | Bumble/Hinge fluidity | Medium |
| Skeleton/loading feel | Static blocks | Shimmer standard | Low-Medium |
| Haptics richness | 2 call sites | around push+haptic, iOS norms | Low-Medium |
| Onboarding | 5 steps, dots, priming | NEAR seconds; BFF one-prompt screens | Low (we're close) |
| Crossed-paths history | None | around History / NEAR Batch | Medium |

---

## 4. V2 UI/animation upgrade plan (prioritized)

Constraints honored: Flutter only, no paid assets/packages required (all doable with built-in AnimationController/CustomPainter; optional free `confetti` package or hand-rolled particles — hand-rolled preferred for $0/control), dark mode, ≥44pt targets, Reduce Motion softens motion but never disables function (Azul lesson), on-device only.

### P0 — before public launch
1. **Match moment celebration** (M): avatars spring in from sides and converge, score-ring burst/ripple, hand-rolled particle confetti in violet palette, shared-tag chips stagger up, success haptic pattern (heavy + light), headline scale-in. Reduce Motion: fade only. *Why: the emotional peak of the product; category-proven retention trigger; currently our flattest screen.*
2. **Profile photos** (L, already known limit): photo upload + crop, photo-forward card header, avatar fallback stays. *Why: trust and appeal; every competitor has them; initial-only reads as unfinished in store screenshots.*
3. **One profile prompt** (M): pick-from-list prompt ("Ask me about…", "Best spot near here?", "Working on…", "Here to find…") shown on card + used as chat icebreaker seed. *Why: Hinge data — prompt interaction beats photo interaction; gives waves a reason.*
4. **Chat icebreakers + context header** (S-M): 3 tappable opener chips generated on-device from shared tags ("You both play cricket — where do you play?"), header strip "Matched · share same college + Hindi · in this room". *Why: blank-chat anxiety is where matches die; WaveHi/Aroundly already do this.*
5. **Radar life** (M): avatar arrival spring (scale 0.6→1 elasticOut + fade), departure fade, BLE "in this room" avatars gentle pulse ring, sweep passing an avatar triggers a brief ring ripple + score-chip pop (sonar ping), center avatar breathing ring while visible. Reduce Motion: static rings, no pulse. *Why: radar is our signature/store-screenshot screen; AirDrop feel is the bar.*

### P1 — launch-window polish
6. **Wave button delight** (S): hand emoji wave rotation wiggle on tap, particle burst (6-8 dots), morph to Waved ✓ with spring overshoot, medium haptic. 
7. **Visibility pill breathing** (S): soft glow pulse while visible (2.4s), countdown ring around eye icon depleting, AnimatedSwitcher on label change, selection haptic.
8. **List/card entrance stagger** (S): cards fade+slide up 24px, 40ms stagger, score rings animate only when visible; Radar↔List crossfade+scale morph instead of cut.
9. **Shared-element transitions** (M): Hero avatar radar/list → profile sheet; sheet drag physics; tab switch fade-through; match screen route fade+scale.
10. **Skeleton shimmer** (S): gradient sweep across skeleton blocks; radar-shaped skeleton (rings + ghost avatars) instead of list skeleton in radar mode.
11. **Pull-to-refresh with radar spin** (S): custom refresh indicator = mini sonar sweep; selection haptic on trigger.
12. **Haptics pass** (S): selectionClick on tabs/chips/segmented control, light on toggle visibility, success pattern on match, warning on block/report confirm.
13. **Onboarding payoff** (S-M): animated progress bar (not just dots), tag chips pop on select with count-up "3 selected — good start", final step = mini radar preview with sample people sweeping in ("This is what you'll see"), permission priming icons animate.
14. **Chat bubble life** (S): bubble entrance (fade+slide+scale from sender side), typing indicator (3 bouncing dots) for simulated/real typing, send button morph to check briefly.

### P2 — differentiation/retention
15. **Daily digest ritual** (L): "Today you crossed paths with N people" evening reveal card with flip/stagger animation (NEAR Batch lesson, adapted: opt-in, bands only). *Why: solves empty-discovery churn, the category's #1 complaint.*
16. **Intent chips on cards/radar** (S): "☕ coffee", "💼 networking", "🏏 play" from goals, shown on card + filter. (NBRLY lesson.)
17. **Wave budget** (S, product decision): e.g. 10 waves/day with refill animation; makes waves high-signal (Ping lesson). Needs Rahul's call — could also hurt early liquidity; recommend generous cap or none until density exists.
18. **Crossed-paths history** (M): private "people you were near" log with context (event/place band), pin to keep. (around/NEAR lesson.)
19. **Full-screen golden tests** (S): radar, card, match, onboarding, chat in dark+light with real font loading, so polish doesn't regress.

Effort key: S ≈ hours, M ≈ 1-2 days, L ≈ multi-day/feature-sized.

---

## 5. Verdict

**Where we already lead:** the GPS+Bluetooth radar identity, rarity-weighted explainable score, time-boxed visibility/ghost privacy UX, professional+social without dating, join-code event cold start, dark-mode design tokens, accessibility semantics. No competitor combines these; most are single-trick (BLE-only, GPS-list-only, events-only, batch-only) and tiny (WaveHi ~3 ratings).

**Where we trail:** emotional/motion layer (static match moment, lifeless radar avatars, cut transitions, 2 haptics), photos, profile personality (prompt), chat first-line help, and an answer for empty discovery. These are exactly the things users *feel* in the first 60 seconds and in store screenshots — Rahul's instinct is right that this decides market capture, because the feature set already wins on paper.

**Top 5 must-fix before public launch:**
1. Match moment celebration (P0-1)
2. Profile photos (P0-2)
3. Profile prompt + chat icebreakers/context (P0-3 + P0-4, one package)
4. Radar life — arrival springs, BLE pulse, sweep-ping ripples (P0-5)
5. Motion basics bundle — wave burst, pill breathing, card stagger, shimmer, haptics pass (P1-6/7/8/10/12; all S, one focused pass)

Daily digest (P2-15) is the top retention bet right after launch. None of this needs paid assets or backend changes; all of it is Flutter built-ins, Reduce-Motion-safe, and testable with goldens.
