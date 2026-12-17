# Test flow and credit economy

Owners: ⚡ Optimization and 🐞 QA.

## 1. Tests
- **Smoke** (~30 s): compiles everything + the minimum of each system. Whoever changes runs it before delivering.
- **Milestone** = a batch that will become a commit. The full battery runs **once per milestone**.
- The runners print **one line per test** and end with `N REGRESSÕES NOVAS | K conhecidas`. Old failures stay in `<tools/tests/known_failures.txt>` and do not block commit.
- Smoke failed? Whoever changed fixes it before notifying anyone.

## 2. Minimum test by area
| Area | Test |
|---|---|
| <code> | <smoke + the feature's test> |
| <UI> | <layout test of the touched screen> |
| <art> | <import without errors> |

## 3. Execution rules
1. One package per chat; coordination groups the requests.
2. A message only when finished or blocked.
3. Cut the output (`| tail`, `grep RESULTADO`); never dump a whole log.
4. Whoever measured leaves the number in a note; the next one reads it instead of measuring again.
5. QA does not redo the work: it only investigates new regressions.
