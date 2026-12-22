# Routine calendar

Status: design confirmed by Andrew. All three steps are built. It builds on the day system from `coach-day` (see "A day" in `docs/DESIGN.md`).

**Goal:** run up to four fighters without making up to 20 choices a day, and without the calendar becoming a chore itself.

## The idea

You stamp whole days, not activities. Each fighter has a usual week that repeats until you change it, so an untouched calendar still works. You step in only for exceptions.

Every fighter uses the same system, and any fighter's day can be played by hand. A planned activity gives the same result as the same activity picked by hand. Hand-play wins only by reacting better.

## Stamps

| Stamp | Training sessions | Everyday activities |
|---|---|---|
| Hard | 3 | 1 |
| Normal | 2 | 3 |
| Rest | 0 | Recovery and mood only |
| Fame | 1 | Stream and teach a class first |
| My call | You play the day by hand | |

- **Coaches:** each fighter has one focus art, or Balanced. The focus coach gets a session every training day. Other sessions rotate among different coaches, then Open gym, before any coach repeats.
- **Without a fight booked:** only the head coach's art and Open gym can be trained. The focus icon is greyed out unless it matches the head coach's art.
- **Everyday activities:** picked by what the fighter needs most. A fighter who cooks at home gets a cooking session when his meals run out. With a fight booked, studying the opponent comes first until it is done. Paid activities stop when cash is low.

## The screen

- Opens from the wall calendar on the desk. It shows last week, this week and the next three: past days crossed off, today marked, every fight circled (the selected fighter's in a thicker line).
- Shows all fighters for one week: one row each, seven days across, with paging to later weeks.
- Each row shows the fighter, his focus, his fight countdown and his usual week. "Repeat every week" appears when the week on screen differs from it.
- Pick a stamp, then tap or drag across days. This changes only those dates.
- "Repeat every week" makes the week on screen his usual week. Locked days and the Rest around a fight are left out.
- Ready-made weeks: Push hard, Balanced, Recover, Build fame.
- Each square has a small energy forecast bar. It turns red where the plan will ease off.
- Hold a square to see its planned activities.

## When the plan meets the day

- **Too tired or hurt:** a training session becomes recovery.
- **Focus coach missing:** another coach he can train with steps in, then Open gym.
- **Changed days:** the square gets a mark, and tapping it gives the reason. Later stamps stay as they are.
- **Time off:** he asks in the morning. Saying yes uses that same day, and its square shows the day off. Later stamps stay as they are.
- **Invitations:** press and sponsors call 2 to 4 days ahead, and you answer on the phone. An ignored call lapses the day before.
- **Locked squares:** agreed special days, the press conference (2 days before a fight, from the second promotion up) and fight night. The last two show as soon as the fight is booked. Locked squares cover the stamp and cannot be painted.
- **Around a fight:** the 2 days before and the 2 days after start as Rest. Sharpness does not drop on the 2 days before. A press conference covers the first of them. You can paint over the Rest days.

## Playing days

- Each morning the desk waits. Open any menu to play by hand, or press "Play days".
- "Play days" runs until something needs you, at about 2 seconds a day. The day is crossed off and each fighter shows one result line. No clips play. Tap to stop after the current day.
- "Finish the day" lets the plan use the time left in a day you started by hand.
- On a mixed day you play your fighter first, then the planned fighters resolve together. Fighters can share a coach with no penalty.

Play stops only for:

1. A My call day, an agreed special day, a press conference or a fight day
2. A time-off request
3. An injury that takes health below 45 (smaller knocks only mark the square)
4. A fighter close to quitting
5. A press or sponsor invitation
6. Cash about to go below zero
7. A fighter becoming ready for a fight, once per fighter. He waits for the next stop and causes one himself only after 3 days without any

The target is one surprise stop every 4-5 days with a full gym, not counting agreed special days or fight stops (press conference, fight day, ready for a fight). To reach it, nobody in the gym asks for time off or gets a call for 4 days after the last request or call. A fighter with a Rest day in the last 3 days does not ask for time off.

## First time

After 3 hand-played days, the head coach points at the wall calendar and offers to run the week. He offers once, and not at all if you open the calendar first. It works with one fighter. Every fighter starts on Balanced.

## Build order

Check with Andrew after each step.

1. **Core and tests:** stamps, usual week, easing off, stop rules and saving. A test runs a full camp with four fighters and counts the stops.
2. **Calendar screen:** painting, focus, ready-made weeks and playback. The "hand him to a coach" control, its 88% gain and its trust loss are removed.
3. **Polish:** live wall calendar and the head coach's introduction. The energy forecast was built in step 2.

## Details

- **Ready-made weeks, Monday to Sunday.** A night gives back 20 energy (it was 44), so Push hard pays off only with good food:

| Week | Mon | Tue | Wed | Thu | Fri | Sat | Sun |
|---|---|---|---|---|---|---|---|
| Push hard | Hard | Hard | Normal | Hard | Hard | Normal | Rest |
| Balanced | Normal | Hard | Normal | Rest | Normal | Hard | Rest |
| Recover | Rest | Normal | Rest | Normal | Rest | Normal | Rest |
| Build fame | Normal | Fame | Normal | Fame | Normal | Fame | Rest |

- **Close to quitting:** trust falls below 15. A fighter leaves at 0.

## In the code

- `data/stamps.json` holds what each stamp does, `data/weeks.json` the ready-made weeks.
- The "calendar" section of `core/game.gd` holds the rules. `play_day()` plays one planned day, `stop()` says why play should stop, `finish_day(f)` completes a day started by hand.
- `forecast(f, days)` runs a copy of the fighter through the same rules without luck. The energy bars and the "hold" card use it.
- The wall calendar is `desk/wall_calendar.gd`, drawn over the painted page. `Game.hand_days` counts the days until the head coach's offer.
- The screen is `ui/menus/calendar_menu.gd`. The desk has "Play days", which becomes "Finish day" once a fighter's day has started.
