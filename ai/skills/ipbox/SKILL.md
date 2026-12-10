---
name: ipbox
description: "Build the monthly IP Box evidence package (Polish) and the per-IP register for one client contract"
disable-model-invocation: true
---

# /ipbox

Collect one month of merged PRs as evidence of creative work for the Polish IP Box relief (art. 30ca and 30cb PIT). Then build the register of that month from the KPiR export. The output is a per-month directory in the private evidence repo. The user commits it.

## Usage

```
/ipbox <client> [YYYY-MM]            work package, at month end
/ipbox <client> register [YYYY-MM]   register, when the KPiR export arrives
```

`<client>` is a key under `[client.*]` in the config. It names the contract, not a GitHub org. One contract can span several orgs, for example the end client's org. `YYYY-MM` defaults to the previous month.

## Sensitive data

Do not read raw financial or contract data. No `Read`, `cat`, `open`, `head`, or `grep` on these files, and no command that prints their content:

- the KPiR export (`KPiR - MM-YYYY.xlsx`),
- `revenue.csv`, `costs.csv`, `register.csv`, `ytd.csv`,
- the time record export,
- invoice PDFs and the contract.

`ipbox-register` reads them and prints counts and checks, never an amount. Give it the path and read only its output.

You can read the results that hold no amounts: `months.csv`, `kpir-tags.csv`, `mapping.txt`, `SHA256SUMS`, `SHA256SUMS.fin`, `log.csv`, `narratives.md`, `invoice.txt`, `prs.json`. Read a patch only where step 5 asks for it.

When a check fails, report the message and stop. Do not open an amount file to find the cause. The user reads it.

## Facts the package must satisfy

- The record must show, per qualified IP, the revenue, the costs, and the income (art. 30cb ust. 1 PIT). The statute sets no form.
- One qualified IP is one merged R&D PR. Its id is `<repo>#<number>`.
- MF explanatory notes (2019) ask for a monthly archived snapshot (¶188) and a project log: description, dates, people, list of works per person (¶192).
- Development work excludes "rutynowe i okresowe zmiany, nawet jeżeli takie zmiany mają charakter ulepszeń" (art. 5a pkt 40 PIT). The log keeps those PRs with class `non-rd`. A log with only R&D looks curated.
- KIS asks: which program or module was created, what existed before, what is new, how the work was planned and tested, and how the rights moved to the client.
- The rights move to the client when the invoice of the month is issued. Never write "acceptance" or "akceptacja" as the transfer moment.

## Paths

- Evidence repo: `~/Documents/ipbox`. Stop if it is not a git repo.
- Config: `~/Documents/ipbox/ipbox.toml`. Stop if `[client.<client>]` is missing. See `ipbox.example.toml` next to this file.
- Month dir: `~/Documents/ipbox/<YYYY-MM>/`.

## Work package

### Step 1 - Resolve the month and read the config

```bash
nua '((date now | format date %Y-%m-01) | into datetime) - 1day | format date %Y-%m'
nua 'open ~/Documents/ipbox/ipbox.toml | get client.<client>'
```

### Step 2 - Fetch

```bash
ipbox-fetch fetch <YYYY-MM> ~/Documents/ipbox/<YYYY-MM> <org>...
```

Pass every org from the config's `orgs` list. The script searches each org on its own and stops with the `gh` error when one is blocked, for example by SAML SSO. This writes `prs.json` and `patches/NNN_repo_title.patch` (full PR patch, all commits). A re-run replaces both and leaves the files from steps 4 to 6 alone. Each row carries a heuristic `class` (`rd`, `non-rd`, `review`) and `reason`, a `ticket` key, and `thin: true` when the body has under 40 words.

### Step 3 - Linear context

Load the `linear-server` MCP tool schemas with ToolSearch. For each row with a `ticket`, call `mcp__linear-server__get_issue`. The ticket title and description give the goal set before the work (¶41). Skip tickets that do not resolve.

### Step 4 - Classify

Propose the final class for every PR. Reason codes:

| class | reason | when |
|---|---|---|
| non-rd | pre-contract | merged before `contract_date`. The fee does not cover it |
| non-rd | bot, deps, ci, chore, style, docs, revert | routine change, no design |
| non-rd | bugfix-routine | restores intended behaviour, no new design |
| rd | bugfix-design | the fix needs a new algorithm or structure |
| rd | feature | new functionality or module |
| rd | redesign | changed structure of an existing module |
| rd | algorithm | new computation or data processing method |
| rd | integration | new connection between systems |

A PR by the taxpayer that holds a commit of a teammate stays `rd`. Class it `non-rd` only when the foreign commits are the bulk of the patch.

For rows with `class: review`, read the patch and decide. Show the full table (number, repo, title, class, reason) in chat. Then ask one `AskUserQuestion`: "Accept the classification?" with options Accept and Change. On Change the user lists PR numbers and the new class in Other. Apply and show the table again.

### Step 5 - Write the month files

Read the patch only for rows with `thin: true` or a bugfix reason. Patches run to hundreds of kilobytes, so read the commit messages in `prs.json` first and then the first 300 lines of the patch. For the rest, the body, the commit messages, the file list, and the ticket suffice.

`log.csv`, one row per PR, every PR:

```
month,ip_id,url,repo,number,merged_at,head_sha,merge_sha,ticket,class,reason,title,title_pl,patch
```

`ip_id` is the client key. `title_pl` is a Polish one-line title of the work. The register uses it as the name of the qualified IP.

`narratives.md`, Polish, present tense, one section per `rd` PR, 4 to 8 sentences in this order:

1. Problem lub potrzeba (wymaganie klienta, ograniczenie istniejącego systemu).
2. Stan przed pracą (co istniało i dlaczego nie wystarczało).
3. Co powstało: nazwany moduł, funkcja, interfejs lub algorytm, ustalony w postaci kodu źródłowego.
4. Element twórczy: decyzja projektowa i odrzucona alternatywa. Nowość w skali przedsiębiorstwa wystarcza.
5. Metoda: zadanie w Linear, przegląd kodu, testy, CI.
6. Rezultat: nowa funkcjonalność lub poprawa użyteczności.
7. Prawa: przeniesione na `<client>` na podstawie umowy z `<contract_date>`, `<rights_clause>`, z chwilą wystawienia faktury za ten miesiąc. Gdy `end_client` jest ustawiony: kod trafia do repozytorium `<end_client>`, klienta końcowego `<client>`.

Section header: `## NNN · <repo>#<number> · <title_pl>`. Footer line: `Źródło: <url> · commit <head_sha> · <ticket> · <patch>`.

End the file with `## Prace nieobjęte ulgą`: one line per `non-rd` PR with the Polish reason.

`invoice.txt`, two lines, each under 150 characters. Check with `str length`:

```
PL: Prace programistyczne B+R: <moduły> wraz z przeniesieniem autorskich praw majątkowych, <miesiąc> <rok>
EN: R&D software development: <modules> with transfer of copyright, <month> <year>
```

Append the month rows to `~/Documents/ipbox/log.csv` (same header as the month log). Drop rows whose `url` is already present before you append.

### Step 6 - Mapping line, ceiling, and applied percent

Ask the user three things in one `AskUserQuestion` round. The skill never estimates them:

1. The number of the invoice for the month.
2. The non-code time percent of the month: review, meeting, and planning entries of the time record, divided by all time.
3. The path of the time record export.

For the first month of a tax year, also ask the IP part percent. It stays fixed for the year, so later months take it from `months.csv`.

```bash
ipbox-fetch mapping ~/Documents/ipbox/<YYYY-MM> <invoice_no>
ipbox-register ceiling ~/Documents/ipbox <YYYY-MM> --non-code-pct <pct> --time-report <path> [--share-pct <pct>]
```

`mapping` writes `mapping.txt`: the invoice number with each R&D PR, its merge date, and its merge commit. `ceiling` writes the `months.csv` row. The ceiling is `(1 - non-code time) × R&D line share`, where the line share counts changed lines in `patches/` without `pre-contract` PRs. The applied percent is the lower of the fixed percent and the ceiling.

### Step 7 - Hash, stamp, and hand over

```bash
ipbox-fetch sums ~/Documents/ipbox/<YYYY-MM>
nix run nixpkgs#opentimestamps-client -- stamp ~/Documents/ipbox/<YYYY-MM>/SHA256SUMS
```

`sums` writes the work manifest. The stamp is the month-end proof, and it is pending for some hours. Tell the user to run `upgrade` on the `.ots` file the next day and to commit it again.

Do not run `sums` again after the stamp. A change to a work file after the stamp breaks the proof, so ask the user first.

Show `git -C ~/Documents/ipbox status --short` and the first lines of `narratives.md`. Propose the commit message `<YYYY-MM>`. Do not commit.

## Register

Run this part when the accounting office sends the KPiR export of the month. Build the months in order. A month needs the register of the month before it in the same tax year.

### Step R1 - Tag the KPiR entries

Ask the user for the path of the export. Then:

```bash
ipbox-register entries ~/Documents/ipbox <YYYY-MM> <path-to-xlsx>
```

This prints each entry without its amount and writes `<YYYY-MM>/kpir-tags.csv`. The `type` column holds a first guess. `[vendors]` in `ipbox.toml` maps a vendor name to a cost type. A type that the file already holds stays on a re-run.

Types for a cost:

| type | letter a | what |
|---|---|---|
| `software`, `internet`, `phone`, `accounting`, `hardware`, `courses`, `zus-social` | yes | the closed list of letter-a costs |
| `health` | no | health contribution |
| `other` | no | rent, bank fees, interest, exchange differences on costs, a negative exchange difference on an invoice |

Types for a revenue entry:

| type | what |
|---|---|
| `invoice` | the invoice of the month. Exactly one |
| `fx-invoice` | exchange difference on the payment of an invoice. Needs `source_invoice`, the number of the invoice it corrects |
| `fx-own` | exchange difference on own funds in a currency account |
| `bank`, `other` | all other entries in "pozostałe przychody" |

Show the table. Ask the user to confirm each `review` row, each `fx-invoice` row with its source invoice, and the split between `fx-invoice` and `fx-own`. The taxpayer sets the types. Do not decide them alone. Edit `kpir-tags.csv` with the answers.

### Step R2 - Build

```bash
ipbox-register build ~/Documents/ipbox <YYYY-MM> <path-to-xlsx>
```

This writes `revenue.csv`, `costs.csv`, `register.csv`, `ytd.csv`, a copy of `months.csv`, and the financial manifest `SHA256SUMS.fin`. Git ignores the four amount files. Rules of the build:

- IP revenue is the invoice at the applied percent, split 1/n across the R&D PRs. All costs and the letter-a costs use the same key.
- An `fx-invoice` entry takes the applied percent and the qualified IPs of its source invoice. Those IPs get a later row with the nexus of their first row.
- The `non-ip` row holds the rest. The `total` row equals the KPiR sums.
- A zero month has R&D PRs and no letter-a cost. Its first rows have no nexus and their income stays at 19%.

The command compares the `total` row with the row "Suma miesiąca" of the export. Stop when it prints `DIFFERS`. Report `zero month: true` to the user.

### Step R3 - Stamp and hand over

```bash
nix run nixpkgs#opentimestamps-client -- stamp ~/Documents/ipbox/<YYYY-MM>/SHA256SUMS.fin
```

Show `git -C ~/Documents/ipbox status --short`. Propose the commit message `<YYYY-MM> register`. Do not commit. Remind the user that the amount files have no git copy. iCloud and the two Macs hold them.

## Important

- Author is always `@me`. Reviews of other people's PRs are not creative work.
- The `gh` token must satisfy the SSO policy of every org in `orgs`. Run the skill on the machine that holds those credentials.
- Amounts live only in `revenue.csv`, `costs.csv`, `register.csv`, and `ytd.csv`. Never write an amount to another file, to chat, to a commit message, or to an issue.
- Do not paste diffs into the narratives. The patch files are the attachment.
- Keep the English PR title and URL in the log as the source link.
- The narratives name the end client. The ruling request does not. Do not copy narrative text into the request.
