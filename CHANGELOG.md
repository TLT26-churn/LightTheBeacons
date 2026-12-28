# Release notes

## 1.10.1 — Guild roster hotfix

- Fix repeated Lua errors when WoW temporarily restricts access to guild members or ranks.
- Use one roster read for beacons and Book of Grudges permissions. Fall back to available guild data and retry when restrictions clear.

## 1.9.2 — Keep guild markers above zone-map artwork

- Fix guildmate and Friend markers disappearing beneath native exploration and fog
  overlays on zone maps, including Winterspring and Felwood. World/city markers
  could remain visible, with different results between characters.
- Use the world map’s native group-member drawing layer and refresh it when the
  canvas changes. Beacon markers stay above guildmate markers.
- Preserve coordinates, marker sizes, per-player filters, saved settings and guild
  ledgers. No map addon is required for the fix.

## 1.9.1 — Honor-system resolutions and grudge alerts

- Count manual Mark avenged completions alongside detected kills on the lifetime
  leaderboard. Include already-saved manual resolutions automatically, preserve
  their manual labels, and keep one point per grudge. Deleting a resolved entry
  still removes its point. Authors can manually resolve their own entries too.
- Register Forever's standalone PARTY_KILL event with attacker/victim GUIDs.
  Automatic resolution no longer depends on the unavailable legacy combat-log
  reader. Match the victim to an existing grudge, reject restricted identities
  and groupmate kills, and deduplicate native/legacy reports of the same kill.
- Allow Shift-dragging grudge popups, with per-character saved positions and
  Move popup / Reset position controls under native Grudges settings.
- Add an enabled-by-default native raid-warning cue for enemy sightings. Add
  an independent sound toggle and a 10-second configurable cross-enemy cooldown;
  retain the one-minute-per-enemy limit and existing mute/hidden-enemy controls.
- Update participating guildmates for consistent honor-system scores; 1.9.0
  continues to exclude manual completions from its own leaderboard display.

## 1.9.0 — Lifetime leaderboard and permanent guild ledgers

- Add a dedicated Leaderboard tab with lifetime verified grudge resolutions,
  avenger rankings, original authors, and links back to each available entry.
  One confirmed killing blow resolves one grudge for one point; manual marks
  do not count. Existing available verified history is included automatically.
- Keep full grudge history and local last-seen observations without automatic
  age expiry. Remove the old 1,200-record cap, including load-time truncation.
  Existing valid saved records remain in place; no reset is required.
- Add **Ledger cleanup** in native addon settings. Guildmates with delete
  permission can review and confirm removal of grudges recorded more than
  90 days ago. Default to resolved entries only; optionally include open debts.
  The review lists affected records and credited resolutions. Confirmation
  rechecks permissions and protects records added or resolved during review.
- Add **Record deleters** settings where the Guild Master can appoint or revoke
  individual guildmates, independently of rank. These appointments grant delete
  and cleanup rights, not editing rights. Members keep control of their own entries.
- Deliberate deletion, including bulk cleanup, removes the grudge's point.
  Shared deletion receipts prevent stale copies from restoring deleted entries.
- Preserve the 1.8.1 guild-identity safeguards and 1.8.2 paced sync/backoff.
  New clients retain compact lifetime credits from older caches without
  sharing private recovery files or mixing records from different guilds.
- Update all participating guildmates for permanent history, the leaderboard,
  and individual appointments. Older versions can still expire their own cache.
  Already-purged details require a surviving guildmate copy or private backup.

## 1.8.2 — Reliable guild history under message throttling

- Pace guild ledger packets below one per second and use smaller history pages.
- Back off rejected sends for 5–60 seconds while retaining unsent entries.
- Start response timeouts after a request is accepted by the game; extend
  incoming history timeouts while valid fragments continue to arrive.
- Prioritize inventory requests and offers ahead of bulk history fragments.
- Show the actual send failure, pending message count and retry countdown.
  Clear stale failure text when sending resumes.
- Verify recovered-history sync, new entries, retries and convergence under a
  simulated one-message-per-second limit. The guild save protection from 1.8.1
  remains included. No private recovery records are part of the download.

## 1.8.1 — Protect saved guild history

- Wait for the guild club ID when its API exists. A temporarily available guild
  name must not be mistaken for a different guild and erase the ledger.
- Preserve the last guild's saved ledger and moderation receipts while guild
  membership is unavailable. Hide the book and discard session traffic during
  that state; a confirmed different guild still receives an empty ledger.
- Pause addon traffic while identity is uncertain and retry loading the ID.
- Add regression checks for delayed IDs, unavailable membership, cold login,
  withdrawal preservation, retries and isolation between different guilds.
- Recovery data is private character SavedVariables, never bundled addon data.

## 1.8.0 — Guild ledger permissions and UI fixes

- Add guild-rank permissions for editing and deleting other members' entries.
  The top two ranks (Guild Master and Officer by default) start enabled; only
  the Guild Master can customize separate edit/delete rights in native
  **Guild permissions** settings. Members retain control of their own entries.
- Add an entry editor with attributed revisions. Preserve the original author,
  enemy, date, location and account; shared deletion records prevent stale
  copies from restoring removed entries. Validate moderation using game roster
  data and require an updated authorized moderator to verify missed moderation.
- Show the enemy's readable level at recording and each entry's age in days.
  Missing/older level data stays unknown; later sightings and edits never
  replace the recorded level. Base inscriptions remain compatible with 1.7.0.
- Show current yards, cooldown seconds and marker percentage beside native
  sliders. Preserve existing player filters on duplicate adds and retain
  success/error feedback after refreshing the list.
- Draw ledger parchment above the opaque window shell. Check atlas availability
  and fall back to Forever's native book parchment or quest texture if needed.
- Preserve the parchment atlas crop when mirroring the left page and move the
  title/navigation below the native top border.
- Validation: 973 headless checks with native death handlers
  and 180 layout cases passed. Live-client visual verification remains pending.

## 1.7.0 — Native settings, attributed chat and themes

- Move the complete per-character configuration into WoW Forever's native
  **Options → AddOns → Light the Beacons** screen. Existing saved choices are
  used in place; no reset or conversion is required. Keep native subcategories
  for beacons, chat, map controls, grudges, phrases and player filters.
- Route `/ltb options`, `/ltb settings`, `/ltb chat`, `/ltb locations`,
  `/ltb filters`, the Rally card Options button, minimap right-click and the
  ledger's Options action to the native Grudges AddOns page; phrase choices
  remain in the native Phrases subcategory.
- Add a master chat-notification switch. Report beacon calls and cancellations
  with zones, and report grudge inscriptions, withdrawals and vengeance with
  the acting player and location. Vengeance now names both the avenger and the
  original scribe for every live addon recipient.
- Add Alliance, Horde and ElvUI-inspired dark themes. The dark skin uses flat
  charcoal panels, one-pixel gray borders, square controls, yellow labels and
  restrained blue accents, with ElvUI's installed Expressway font when present
  and a built-in WoW fallback. No ElvUI media is copied or bundled. Apply the
  selected skin, faction crest, map markers, alerts and chat-prefix color
  immediately.
- Rebuild the Book of Grudges as a private, facing two-page Blizzard-style book using
  the game's `Book-bg` atlas, Friz/Morpheus fonts, spellbook page arrows,
  standard close button and standard action controls. ElvUI skins that private
  reader through its public skin helpers and honors its parchment-removal
  preference; the global Blizzard item-text window is never hijacked.
- Keep Alliance and Horde books on their selected faction-colored shell and
  native parchment even when ElvUI is installed. Invoke ElvUI's destructive
  parchment skin only when the ElvUI Dark theme is actually selected.
- Open on a searchable enemy index ordered by unavenged status and newest
  entry. Give every enemy a dedicated folio listing all entered grievances,
  their scribes, dates and zones, plus attributed vengeance details. Persist
  the player's local last-seen observation for 90 days without broadcasting it.
- Add a separate EllesmereUI theme using the suite's public live skin values
  for its current accent, panel color, font and border treatment. Both flat UI
  themes render from Light the Beacons' own original 8x8 tintable primitive;
  no ElvUI or EllesmereUI artwork is copied into the addon.
- Register both integrations through their documented public skin callbacks so
  their live profile media is ready before the selected theme is painted.
- Replace compressed dialog slices on faction-theme buttons with flat one-pixel
  controls, vertically center their labels, and widen the Rally header actions
  so Horde text no longer clips, wraps or collapses into an ellipsis.
- Preserve the `LTB1` and `LTBGR1` guild protocols, privacy behavior, saved
  ledgers, discovered flights and compatibility with older clients. Validate
  876 simulated-client checks, including native category routing and a
  three-client attributed-vengeance exchange.

## 1.6.4 — Local chat activity notices

- Add local chat notices for beacon lighting/extinguishing, answers to your
  beacon, and your own response to a call. A shared beacon gets one answer
  confirmation, even while acknowledgements are sent to each caller.
- Add attributed notices for recorded, avenged and withdrawn grudges. Saving
  several selected death attackers produces one short summary.
- Add four per-character switches under Options → Chat notices (`/ltb chat`).
  Beacon and grudge activity default on; nearby joins and sightings default off.
- Respect global mute, beacon Silence/Hide and instance settings, and hidden
  grudge enemies. History syncing and duplicate traffic do not replay notices.
  Chat output is local only, with no public chat or extra network messages.
- Keep horn cooldowns and popup preferences independent. An opted-in nearby
  join chat line still does not create another horn or popup.

## 1.6.3 — Shared beacons, quieter horns and reliable PvP death actions

- Keep Blizzard's Release Spirit, Death Recap, timers and resurrection controls
  untouched. Dock guild actions below or beside them, with a safe layout fallback.
- Require confirmed hostile-player involvement for automatic beacon/grudge death
  prompts. Mob-only, environmental and unknown/restricted deaths stay quiet.
- Review up to 32 detected attackers, with individual selection and a confirmed
  killing-blow label. Ask before sharing by default. Retry delayed recap data,
  reject stale incidents, preserve selections and keep review after spirit release.
- Combine nearby calls into one card and brazier by default, within 100 yards
  (25–250 configurable, or off). Joins update silently without creating or
  restarting a notification. Each caller retains messages, expiry and cancellation.
- Add a shared local horn cooldown of 30 seconds (0–120 configurable). Separate
  calls remain visible during the cooldown. Add an independent popup switch.
- Shrink map markers to 75% by default (50–150 configurable), preserve their
  displayed size while zooming, project broader-map locations into matching zones,
  and reattach pins when a map skin replaces the canvas.
- Disable beacon calls, notifications, pins and guidance in dungeons/raids by
  default; allow manual activity with an opt-in setting. Automatic death actions
  remain outdoor-only; battlegrounds and arenas stay excluded. Location sharing
  and manual ledger use retain independent settings.
- Remove player-facing sound tests and sample previews. Open `/ltb settings`
  for new options; retain read-only diagnostics and `/ltb deathdock`.
- Preserve character saves and guild protocol compatibility. Validate the same
  portable Windows/Linux ZIP with 798 headless checks and 180 native death-layout
  cases. Live combat attribution and third-party skins depend on the game client.

## 1.6.2 — Prompt for a grudge after death

- Add the missing post-death grudge prompt. Prefill confirmed killers and let
  players review the grievance before sharing it with the guild.
- Offer a manual fallback after about three seconds when the client cannot
  identify the killer. Never invent a name or label a manual account verified.
  Suppress prompts for readable lethal NPC/environmental damage and instances.
- Add Ask first (default), Auto-save, and Off to the book's Settings. Preserve
  an existing disabled death option; move previously enabled recording to Ask first.
- Deduplicate death events, cancel pending prompts on resurrection/guild changes,
  respect global alert mute, preserve unfinished entries and retain the death zone.
- Validate 539 simulated-client checks, native UI renders, Lua syntax and the
  extracted portable ZIP. Live PvP attribution still needs an in-game check.

## 1.6.1 — Clearer Grudges controls

- Title the tome **Grudges**, retaining the aged parchment and fantasy lettering.
- Give editable fields outlines, typing hints and focus highlights. Frame buttons
  and tabs so actions are visibly clickable; use direct labels for adding, saving
  and marking a grudge avenged.
- Remove decorative slogans from the main pages and use concise default notices.
  Optional themed phrases remain available in Phrases; saved choices are kept.
- Add public gallery previews with synthetic sample names.
- Preserve guild-ledger compatibility, saved grievances, flight data and settings.
- Validate 493 simulated-client checks and the extracted Windows/Linux ZIP.


## 1.6.0 — The guild Book of Grudges

- Integrate an aged, iron-bound ledger into Light the Beacons. Open it from the
  Rally card or `/ltb grudges`; browse names and turn individual grievance pages.
  Keep the approved dark tome, clear title, signed notes, scratched tallies and
  cracked wax seals. Bundle original materials and OFL fonts for Windows/Linux.
- Share inscriptions, vengeance and author withdrawals through a separate guild
  addon protocol. Preserve the original grievance when a debt is avenged. Show
  who wrote and who answered each wrong, with date, zone and evidence type.
- Recover missed history from online guildmates in bounded batches. Validate
  live sender identity, scope every event to its guild, bound fragment buffers,
  retry delayed sends, deduplicate records and cap retained history at 90 days
  and 1,200 events. Relayed historical attribution trusts the supplying guildmate.
- Record confirmed outdoor PvP deaths and your own readable killing blows when
  supported; retain manual inscription and witnessed-vengeance confirmation.
  One confirmed kill settles at most one oldest unpaid debt. Never infer an
  enemy from a name alone or read restricted combat data.
- Add local target/mouseover warnings, personal hidden names, phrase choices and
  independent book settings. Sightings are not transmitted or saved. Turning
  book sharing off pauses its network and automatic recording.
- Keep notices in one separate bottom slot; retain beacon alert behavior, known
  flights, riding detection, Friends, map sharing and existing saved settings.
- Validate 493 simulated-client checks, native Lua book renders, bundled assets
  and the extracted Windows/Linux ZIP. Live guild sync and PvP attribution
  still require in-game verification.

## 1.5.0 — Friends and quiet alerts

- Add a global beacon-alert mute that suppresses live horns, popups, response
  celebrations and death prompts while preserving location sharing, call lists,
  responder counts and manual calls. Dismiss queued alerts and stop addon sounds
  immediately. Explicit test/preview actions remain available.
- Add private per-character Friend marks in Friends & filters. Preserve existing
  beacon and location filters when toggling Friend status, and retain all choices
  through reloads.
- Add Friends-only map filtering for shared positions and beacon pins, retaining
  your own beacon. Keep sharing, call lists and alert choices independent.
- Use WoW's native Alliance shield for Friends, keeping the existing Alliance
  lion for regular guildmates and royal brazier for active beacons. Refresh icons
  immediately on Friend/filter changes and when reusing a map pin.

- Add All Rights Reserved with Free Player Use terms to the source and addon ZIP;
  preserve the separate Lodestar MIT license and third-party notices.
- Add player privacy information covering default-on guild position broadcasts,
  message/response visibility, local saves, opt-out controls and retention limits.
- Clear expired or invalid saved beacons at login, including stale incident
  coordinates, message text and responder names. Preserve settings and templates.
- Reference Blizzard textures from the installed WoW client instead of bundling
  copies; keep the original royal brazier and native horn/sound references.
- Keep WoW Forever 1.60.1 / interface 16001 support in one Windows/Linux ZIP.
- Validate 309 simulated-client checks, native Lua settings renders and the
  extracted portable ZIP. Live texture rendering awaits the user's reload.

## 1.4.0 — Guild watch

- Share guild addon users' positions about every 10 seconds without a lit beacon.
  Sharing defaults to on, with a persistent opt-out in Map & beacon controls.
  Withdraw markers when sharing is disabled or positions are unreadable; stale
  positions expire after 45 seconds. No location history is saved.
- Show locations and beacons on zone, continent and full Azeroth maps using the
  client's map transforms. Distinguish Alliance lion location pins from brazier
  beacon pins. Add tooltips, map waypoints and right-click access to player filters.
- Add local hide-all and individual location filters, independently of sharing.
  Beacon filters offer Normal, Silence (keep calls without horn/popup), and Hide
  (also remove their calls/pins and stop guidance to them).
- Remove the own-beacon popup. Confirm in the card or floating button instead.
  Queue incoming alerts during response celebrations to prevent overlapping text.
- Add a small royal brazier enabled by default: click to light/extinguish,
  Shift-drag to move, right-click for the full card. Settings can hide it; save
  explicit visibility choices and position per character.
- Add `/ltb locations`, `/ltb filters` and `/ltb button`. Preserve existing saves,
  messages, native horn and beacon compatibility with earlier addon versions.
- Validate 276 simulated-client checks, native Lua layout renders and one portable
  Windows/Linux ZIP. Live multiplayer location sharing still needs in-game testing.

## 1.3.0 — Compact Rally card

- Replace the large main window with a 400-pixel-wide Rally card. Keep the caller,
  message, estimated travel and answer action visible; expand Details for the
  route, location, responders and map. Multiple calls gain a compact pager.
- Add a short next-step strip after answering. Expanded details support stopping
  and resuming guidance without sending duplicate responses. Long routes scroll.
- Bundle the original royal blue-and-gold brazier texture for the card, incoming
  alert, minimap button, death prompt and map pins. Keep the Alliance lion crest.
- Move the Whitebeard Tinkerton credit into Options. Settings include sound,
  automatic calls, travel pace, flight refresh, message templates and previews.
- Show your own call with an extinguish action and no self-route or ETA.
- Include the previously local 1.2.0–1.2.1 message templates and native sound fixes.
- Preserve character saves and validate 222 simulated-client checks, native Lua
  layout renders and a portable Windows/Linux ZIP. Live multiplayer and automatic
  PvP attribution still require in-game confirmation.

## 1.2.1 — Own-beacon and sound fixes

- Your own alert opens your beacon details. It never answers the call, adds you
  as a responder, starts rescue navigation or changes your waypoint.
- Guard the answer action itself against self-answering, and stop previous
  rescue guidance when lighting your own beacon.
- Play the native DwarfHorn asset directly (FileDataID 566064, Master channel),
  confirmed audible on the live Forever client. Use the same direct method for
  the Alliance response fanfare (569543); keep sound-kit fallback support.
- Treat missing playback results as failures. Sound tests report the result and
  current audio settings; `/ltb sound` shows diagnostics without playing anything.
- Preserve the three message templates and existing saves. Validate 195 checks
  and the portable Windows/Linux ZIP. Compact UI options remain previews only.

## 1.2.0 — A reason to ride

- Add an Alliance-themed message window for manual calls, the key binding and
  death prompts. Send an optional message of up to 48 characters with your beacon.
- Save, reuse, replace or clear up to three quick-message templates per character.
  Choosing or saving a template does not send a call.
- Show the caller's message in incoming alerts, caller details and map-pin tooltips.
- Preserve templates and the active call's message across reloads. Late-joining
  guildmates receive the message when querying active beacons.
- Keep automatic PvP alerts immediate and free of stale drafts. Handle delayed,
  duplicate and cancelled messages without extra horns or resurrected calls.
- Preserve beacon delivery to older addon versions; update to 1.2.0 to display
  custom messages. All traffic remains on the hidden guild addon channel.
- Validate 177 simulated-client checks and one portable Windows/Linux ZIP.
  Live guild message delivery still needs in-game confirmation.

## 1.1.0 — The Alliance answers

- Ship the approved Alliance design: navy and gold, lion crest, grouped caller
  details, numbered routes with aligned times, current-step highlight and checks.
- Use WoW's native Horn of Cenarius / Dwarf Horn (10843) for beacon calls and the
  Alliance capture fanfare (8173) for the caller's first response. Remove the
  synthesized recording; no external or movie sound files are included.
- Celebrate the first responder with a glowing lion banner, their name and ally
  count. Later allies get a shorter visual update; duplicates and reloads do not
  replay the first-response fanfare. Add `/ltb rally` as a local preview.
- Include the flight-discovery fixes and automatic no-mount/60%/100% riding
  detection from 1.0.2–1.0.3, previously installed locally only.
- Keep guild addon alerts private and include the Whitebeard Tinkerton credit.
- Validate one Windows/Linux (Wine/Proton) ZIP with 129 simulated-client checks.
  Live multiplayer delivery and audio playback still need in-game confirmation.

## 1.0.3

- Automatically plan ground legs using the responding character's trained riding
  tier: none, 60%, or 100%. Read the riding skill rank, with learned riding spells
  as a fallback; never infer training from level or maximum skill rank.
- Replan active guidance when riding training changes. Keep flight and public
  transport times independent of mount speed.
- Replace manual mount-tier selection with Auto and an on-foot override.
  Unreadable training safely uses walking speed and reports that it is unverified.
- Preserve character saves and add regression coverage for training upgrades,
  separate characters, missing/restricted APIs, overrides and active flight travel.
- The Alliance theme and replacement sound candidates remain separate previews.

## 1.0.2

- Fix routes to unvisited destinations such as Gadgetzan: only an open flight
  master can confirm current/reachable flight points. Never trust Forever’s
  world-map `isUndiscovered=false` flag as evidence of discovery.
- Clear the old unverified discovery and node-position caches once, preserving
  settings, active calls, learned connections and measured flight times.
- Learn new node positions from the actual taxi map and replan active routes
  after a scan. Explain when a flight-master visit is needed.
- Add regression coverage for false Gadgetzan discovery, migration, closed or
  partial maps, map-transition pins, restricted states and reload persistence.

## 1.0.1

- Fix `/ltb` failing to register on Forever by replacing the removed
  `NEW_TAXI_PATH` event with `TAXI_NODE_STATUS_CHANGED`.
- Load key bindings through WoW’s dedicated binding loader instead of the TOC.
- Add regression coverage for rejected event names and real login/reload event order.
- One portable addon ZIP for Windows and Linux through Wine/Proton.

## 1.0.0 — initial local build

- Private guild addon alerts, war horn, WoW-style window and compact banner.
- Personal flight discovery, estimated routes, transport links and map guidance.
- Manual distress/death calls and optional confirmed PvP death detection.
