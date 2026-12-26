# Working on Lubdub

A Spotify player in [Blood](https://github.com/anomalyco/blood). Read `docs/architecture.md` before
changing its structure. What a machine can check is checked. This file holds the rest.

## The check

```sh
blood run check.main
```

It runs our rules, then `blood check` and `blood lint` on our own folders (on everything, Blood
complains about its own `objc`), builds the app for Linux and Windows
up to the last step, and runs `blood test`. All must be clean, advice
included. Run it before saying that something is done. `-- --quick` runs only our rules, as the
commit hook does. Turn the hooks on once with `git config core.hooksPath .githooks`.

If a rule is wrong for one file, add `rule path reason` to `tools/check/exceptions.txt`. If it is
wrong in general, change the rule and its test. Never work around it.

## Write Blood, not another language in Blood

Before you build something, look for it: `blood guide TOPIC`, `blood map --sig 'std.*'`,
`blood show NAME`. The compiler version is pinned, so trust these over memory.
Blood's own packages are listed in `blood guide packages`, and many jobs are done there already.
Measure before swapping our code for theirs: `docs/architecture.md` lists what we looked at.

- A value with a rule is a type: `type Percent = u64 where self <= 100`. Then no one checks it twice.
- Derive it: `cli.Command` for arguments, `std.Json` for JSON, `std.Draw` for random test input,
  `std.Name` and `std.Show` for text.
- The outside is a `service` in `needs`, and tests `provide` another layer. Pass no flags or
  callbacks for that.
- Say what can go wrong in `fails`. Catch errors by name, never all at once.
- Match every case of our own enums, without `_`, so that a new case is a compile error.
- Closed handles are `linear`. Threads are `scope` and `fork`, never loose.
- State a fact once: a `const` table before a second `match` over the same enum.

## Design

- Safety first, then speed, then comfort. No debts: fix it now or leave it out.
- `core` decides and never reaches outside. It asks with an `Effect` and hears back with `News`.
- Everything has a limit: loops, queues, lists, caches, retries and waiting times.
- Data from outside is wild. It may be wrong, late, huge or missing, and must never stop the app.
- `assert` what must be true where state changes. Do not assert what a type already says.
- Sketch the cost of hot code before writing it, then measure with `blood bench` or `blood profile`.
- No new dependency without asking first. Blood's own packages are fine.

## Tests

- A bug gets a test that fails first.
- Prefer one random test over ten examples: `verify.property`, with `t.draw<T>()`.
- A new page goes into `app/view/lint_tests.blood`, where Blood checks its layout and contrast.
- Tests do not see the picture. After any change to drawing or to `main`, look at one:
  `blood run --release app.main -- --demo --shot FILE`, with `--open spotify:album:1` for another
  page. It opens no window.

## Work

- One person takes a change from start to finish, on a branch, and opens a pull request.
- Small commits that say why. Read the result of each step before the next one.
- Report what was run and what was not. "Should work" is not done.
- Update the docs in the same change.

## Never

- Commit Soloist, a key, account data, or anything private about a person or their other projects.
- Crop, blur, animate or cover album artwork. Spotify's rules forbid it.
- Take code from elsewhere without its notice in `NOTICE.md`.
