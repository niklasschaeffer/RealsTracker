# Reals Tracker

A WoW Forever addon for Tarnished Undermine Reals. It needs EllesmereUI and uses its official Plugin API.

- **Small window**: Reals held and cap, Reals still lootable today, time to the daily reset. Move it in EUI's Unlock Mode.
  Left-click opens the boss list, right-click the settings. Hover for your other characters.
- **Boss list** (`/rtr`): every boss that drops Reals, by dungeon. Click a boss to mark it as looted today.
- **Automatic tracking**: picking up a Real ticks the boss it came from. All ticks expire at the daily reset.
- **Loot reminder**: shows after a boss dies that can still pay you today, until you loot it.

`+` and `?` mean bosses whose drop is unconfirmed. The addon learns their payout, and any boss missing from the list,
the first time one drops a Real for you. Payouts come from community guides (Method.gg, by way of Keep It Real).

## Development

    ./build.sh    # runs the tests, then writes dist/RealsTracker-<version>.zip

`curseforge/` holds the project page's text and logo. MIT licensed, see `LICENSE`.
