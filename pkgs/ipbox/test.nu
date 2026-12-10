use std/assert
use lib.nu *

let r = (month-range 2026-10)
assert equal $r {start: '2026-10-01', end: '2026-10-31'}
assert equal (month-range 2026-12) {start: '2026-12-01', end: '2026-12-31'}
assert equal (month-range 2028-02).end '2028-02-29'
assert error { month-range 2026-13 }
assert error { month-range october }

assert equal (ticket-id 'Add export' 'Closes MAR2-1476, uses SHA-256' 'hlib/mar2-1476-export') MAR2-1476
assert equal (ticket-id 'UTF-8 fix' 'CRC-16/XMODEM and RS-232' 'main') null

assert equal (patch-name 7 widget 'Add CSV export: v2 (draft)') '007_widget_add-csv-export-v2-draft.patch'
assert (is-thin 'short')
assert not (is-thin ((1..50 | each { 'word' }) | str join ' '))

def cls [title: string, labels: list<string> = [], files: list<string> = []] {
  classify {title: $title, labels: $labels, files: $files}
}
assert equal (cls 'Add CSV export' [] [src/export.rs]) {class: rd, reason: feature}
assert equal (cls 'Revert "Add CSV export"') {class: non-rd, reason: revert}
assert equal (cls 'Bump rack to 3.1.2' [dependencies]) {class: non-rd, reason: deps}
assert equal (cls 'Update lockfile' [] [Cargo.lock]) {class: non-rd, reason: deps}
assert equal (cls 'Upgrade Node to v22' [] [.tool-versions Dockerfile]) {class: non-rd, reason: deps}
assert equal (cls 'chore: tidy imports') {class: non-rd, reason: chore}
assert equal (cls 'ci: cache gems' [] [.github/workflows/ci.yml]) {class: non-rd, reason: ci}
assert equal (cls 'Pin runner image' [] [.github/workflows/ci.yml]) {class: non-rd, reason: ci}
assert equal (cls 'docs: explain retries' [] [README.md docs/retries.md]) {class: non-rd, reason: docs}
assert equal (cls 'style: run prettier') {class: non-rd, reason: style}
assert equal (cls 'fix(export): handle empty rows' [] [src/export.rs]) {class: review, reason: bugfix}
assert equal (cls 'Handle empty rows' [bug] [src/export.rs]) {class: review, reason: bugfix}

# End-to-end against a fake gh on PATH.
let tmp = (mktemp -d)
let bin = ($tmp | path join bin)
let fixtures = ($tmp | path join fixtures)
mkdir $bin $fixtures

[{url: 'https://github.com/acme/widget/pull/7'}] | to json | save ($fixtures | path join search.json)
{
  url: 'https://github.com/acme/widget/pull/7'
  number: 7
  title: 'Add CSV export'
  body: 'Implements MAR2-12.'
  mergedAt: '2026-10-05T10:00:00Z'
  headRefOid: 'abc123'
  headRefName: 'hlib/csv-export'
  mergeCommit: {oid: 'def456'}
  author: {login: zengraf}
  labels: [{name: feature}]
  commits: [{oid: 'abc123', messageHeadline: 'Add CSV export'}]
  files: [{path: 'src/export.rs'}]
  additions: 120
  deletions: 3
  reviews: [{state: APPROVED}]
} | to json | save ($fixtures | path join view.json)
"From abc123 Mon Sep 17 00:00:00 2001\nSubject: [PATCH] Add CSV export\n" | save ($fixtures | path join pr.patch)

$"#!/bin/sh
echo \"$@\" >> ($tmp)/calls
case \"$1 $2\" in
  'search prs')
    case \"$@\" in
      *'--owner acme '*) cat ($fixtures)/search.json ;;
      *'--owner sso '*) echo 'Access to the requested organization sso is blocked by SAML single sign-on.' >&2; exit 1 ;;
      *) echo '[]' ;;
    esac ;;
  'pr view') cat ($fixtures)/view.json ;;
  'api repos/acme/widget/pulls/7') cat ($fixtures)/pr.patch ;;
  *) echo \"unexpected gh $@\" >&2; exit 1 ;;
esac
" | save ($bin | path join gh)
^chmod +x ($bin | path join gh)

let script = ($env.FILE_PWD | path join ipbox-fetch.nu)
let out = ($tmp | path join 2026-10)
def --wrapped fetch [...args] {
  do { $env.PATH = ($env.PATH | prepend $bin); ^$nu.current-exe --no-config-file --no-std-lib --include-path $env.FILE_PWD $script ...$args } | complete
}

let r = (fetch fetch 2026-10 $out)
assert equal $r.exit_code 1
assert str contains $r.stderr 'at least one GitHub org'

let r = (fetch fetch 2026-10 $out acme sso)
assert equal $r.exit_code 1
assert str contains $r.stderr 'gh search in sso failed'
assert str contains $r.stderr 'blocked by SAML'

let r = (fetch fetch 2026-10 $out acme other)
assert equal $r.exit_code 0 $r.stderr
let calls = (open ($tmp | path join calls))
assert str contains $calls 'search prs --owner acme --author @me --merged --merged-at 2026-10-01..2026-10-31'
assert str contains $calls 'search prs --owner other --author @me'

let rows = (open ($out | path join prs.json))
assert equal ($rows | length) 1
let row = $rows.0
assert equal $row.repo acme/widget
assert equal $row.ticket MAR2-12
assert equal $row.class rd
assert equal $row.merge_sha def456
assert equal $row.thin true
assert equal $row.patch 'patches/001_widget_add-csv-export.patch'
assert str contains (open --raw ($out | path join $row.patch)) 'Subject: [PATCH] Add CSV export'

"month,url\n" | save ($out | path join log.csv)
let r = (fetch fetch 2026-10 $out acme)
assert equal $r.exit_code 0 $r.stderr
assert equal (open --raw ($out | path join log.csv)) "month,url\n"

let r = (fetch sums $out)
assert equal $r.exit_code 0 $r.stderr
let sums = (open --raw ($out | path join SHA256SUMS))
assert str contains $sums '  patches/001_widget_add-csv-export.patch'
assert str contains $sums '  log.csv'
assert not ($sums | str contains SHA256SUMS)
assert equal ($sums | lines | length) 3

"month,ip_id,url,repo,number,merged_at,head_sha,merge_sha,ticket,class,reason,title,title_pl,patch
2026-10,acme,u1,acme/widget,7,2026-10-05T10:00:00Z,abc123,def4567890abcdef,MAR2-12,rd,feature,Add CSV export,Eksport CSV,patches/001_widget_add-csv-export.patch
2026-10,acme,u2,acme/widget,8,2026-10-06T10:00:00Z,abc124,def457,,non-rd,chore,Tidy,Porządki,patches/x.patch
" | save -f ($out | path join log.csv)
let r = (fetch mapping $out 'FV/2026/001')
assert equal $r.exit_code 0 $r.stderr
assert equal (open --raw ($out | path join mapping.txt)) "Faktura FV/2026/001 obejmuje przeniesienie autorskich praw majątkowych do programów: widget#7 (2026-10-05, def4567890ab)\n"

def --wrapped register [...args] {
  ^$nu.current-exe --no-config-file --no-std-lib --include-path $env.FILE_PWD ($env.FILE_PWD | path join ipbox-register.nu) ...$args | complete
}
"PL: Prace B+R, październik 2026\nEN: R&D work, October 2026\n" | save -f ($out | path join invoice.txt)
"time" | save ($tmp | path join time.csv)
let r = (register ceiling $tmp 2026-10 --non-code-pct '10,0' --time-report ($tmp | path join time.csv))
assert equal $r.exit_code 1
assert str contains $r.stderr 'give --share-pct'
let r = (register ceiling $tmp 2026-10 --non-code-pct '10,0' --time-report ($tmp | path join time.csv) --share-pct 95)
assert equal $r.exit_code 1
assert str contains $r.stderr 'x.patch'
"+a\n" | save ($out | path join patches x.patch)
let r = (register ceiling $tmp 2026-10 --non-code-pct '10,0' --time-report ($tmp | path join time.csv) --share-pct 95)
assert equal $r.exit_code 0 $r.stderr
let m = (open --raw ($tmp | path join months.csv) | from csv --no-infer | get 0)
assert equal ($m | select month ip_id share_pct rd_prs total_prs invoice_pl non_code_time_pct ceiling_pct applied_pct invoice_no) {month: '2026-10', ip_id: acme, share_pct: '95.0', rd_prs: '1', total_prs: '2', invoice_pl: 'Prace B+R, październik 2026', non_code_time_pct: '10.0', ceiling_pct: '0.0', applied_pct: '0.0', invoice_no: ''}
assert equal $m.time_report_sha256 ('time' | hash sha256)
let r = (register ceiling $tmp 2026-10 --non-code-pct '10,0' --time-report ($tmp | path join time.csv) --share-pct 90)
assert equal $r.exit_code 1
assert str contains $r.stderr 'stays fixed'
open --raw ($tmp | path join months.csv) | str replace '95.0' '95' | save -f ($tmp | path join months.csv)
let r = (register ceiling $tmp 2026-10 --non-code-pct '10,0' --time-report ($tmp | path join time.csv))
assert equal $r.exit_code 0 $r.stderr
rm ($out | path join mapping.txt) ($out | path join patches x.patch)
"month,url\n" | save -f ($out | path join log.csv)
"x\n" | save ($out | path join SHA256SUMS.ots)
"x\n" | save ($out | path join register.csv)
let r = (fetch sums $out)
assert equal $r.exit_code 0 $r.stderr
assert equal (open --raw ($out | path join SHA256SUMS) | lines | where { $in !~ 'invoice.txt' }) ($sums | lines)

rm -rf $tmp

assert equal ('12 345,67' | parse-amount) 1234567
assert equal ("1\u{a0}000,05" | parse-amount) 100005
assert equal (1234.56 | parse-amount) 123456
assert equal ('-3,10' | parse-amount) (-310)
assert equal ('' | parse-amount) null
assert equal (null | parse-amount) null
assert equal (1234567 | fmt-amount) '12345.67'
assert equal (5 | fmt-amount) '0.05'
assert equal (-310 | fmt-amount) '-3.10'
assert equal ('74,8' | parse-tenths) 748
assert equal (748 | fmt-tenths) '74.8'
assert equal (10000 | fmt-nexus) '1.0000'
assert equal (null | fmt-nexus) ''
assert equal ('1.0000' | parse-nexus) 10000
assert equal ('' | parse-nexus) null
assert equal (pct-share 15000 800) 12000
assert equal (pct-share 125 500) 63
assert equal (split-even 10000 3) [3333 3333 3334]
assert equal (split-even -100 3) [-33 -33 -34]
assert equal (split-even 100 0) []
assert equal ("From abc Mon Sep 17\nSubject: [PATCH] x\n\n- a bullet in the message\n---\n a.rs | 2 +-\n\ndiff --git a/a.rs b/a.rs\n--- a/a.rs\n+++ b/a.rs\n@@ -1 +1 @@\n-old\n+new\n+more\n-- \n2.43.0\n" | patch-lines) 4
assert equal (ceiling-tenths 120 8500 10000) 748
assert equal (ceiling-tenths 35 9640 10000) 930
assert equal (ceiling-tenths 0 0 0) 0

def kpir-row [cells: record] {
  0..20 | reduce --fold [] {|i, acc| $acc ++ [($cells | get --optional ($i | into string))] }
}
let sheet = [
  (kpir-row {'0': 'Lp.', '2': 'Data zdarzenia'})
  (kpir-row {'0': '(1)', '2': '(2)'})
  (kpir-row {'0': '5', '2': '28.11.2026', '3': '1234567890', '4': 'sprzedaż usług', '5': '20 000,00', '11': '20 000,00'})
  (kpir-row {'2': 'KSEF-1', '3': 'Acme FZ-LLC'})
  (kpir-row {'2': 'FV/1/11/2026', '3': 'Dubai'})
  (kpir-row {'0': '6', '2': '05.11.2026', '4': 'import usług', '16': '400,00', '17': '400,00'})
  (kpir-row {'3': 'Vendor Inc'})
  (kpir-row {'2': 'INV-9'})
  (kpir-row {'0': '11', '2': '12.11.2026', '4': 'różnice kursowe', '6': 150.0, '11': 150.0})
  (kpir-row {})
  (kpir-row {'2': 'RKRE/1/11/2026'})
  (kpir-row {'0': 'Suma strony:', '11': '1,00', '17': '1,00'})
  (kpir-row {'0': 'Suma miesiąca:', '11': 20150.0, '17': 400.0})
]
let entries = (kpir-entries $sheet)
assert equal ($entries | length) 3
assert equal $entries.0 {kpir_lp: 5, date: '2026-11-28', doc_no: 'FV/1/11/2026', vendor: 'Acme FZ-LLC', description: 'sprzedaż usług', side: revenue, column: sales, amount: 2000000}
assert equal ($entries.1 | select side vendor doc_no amount) {side: cost, vendor: 'Vendor Inc', doc_no: 'INV-9', amount: 40000}
assert equal ($entries.2 | select side column doc_no amount) {side: revenue, column: other, doc_no: 'RKRE/1/11/2026', amount: 15000}
assert equal (kpir-month-sum $sheet) {revenue: 2015000, costs: 40000}
assert equal (kpir-month-sum ($sheet | first 3)) null
assert error { kpir-entries [(kpir-row {'0': '7', '2': '01.11.2026', '4': 'pusty'})] }
assert equal ($entries | each {|e| propose-type $e }) [invoice review fx-invoice]
assert equal (propose-type {side: cost, column: cost, description: 'Usługa księgowa'}) accounting
assert equal (propose-type {side: cost, column: cost, description: 'zapłacona składka zdrowotna'}) health
assert equal (propose-type {side: revenue, column: other, description: 'odsetki bank'}) bank

# The numbers of docs/prototypes/register in the evidence repo, month 2026-11.
let oct_ips = [[ip_id ip_name nexus]; ['m#2001' A 10000] ['m#2002' B 10000] ['m#2003' C 10000]]
let nov = (build-month {
  month: '2026-11', applied: 748, invoice_no: 'FV/1/11/2026', invoice_lp: 5
  ips: [[ip_id ip_name]; ['m#2101' D] ['m#2102' E]]
  revenue: [
    {kpir_lp: 5, revenue_type: invoice, source_invoice: '', amount: 2000000}
    {kpir_lp: 11, revenue_type: fx-invoice, source_invoice: 'FV/1/10/2026', amount: 15000}
    {kpir_lp: 12, revenue_type: fx-own, source_invoice: '', amount: 2000}
    {kpir_lp: 13, revenue_type: bank, source_invoice: '', amount: 500}
  ]
  costs: [{cost_type: software, amount: 40000} {cost_type: accounting, amount: 30000} {cost_type: health, amount: 50000}]
  sources: {'FV/1/10/2026': {applied: 800, ips: $oct_ips}}
  prior_ytd: {cum_revenue_ip: 1600000, cum_costs_ip: 96000, cum_income_ip: 1504000, cum_cost_a: 56000, cum_qualified_income: 1504000, cum_income_19: 376000}
})
let reg = $nov.register
assert equal ($reg | get row) [ip ip ip ip ip non-ip total]
assert equal ($reg.0 | select revenue costs income cost_a nexus qualified_income income_19) {revenue: 748000, costs: 44880, income: 703120, cost_a: 26180, nexus: 10000, qualified_income: 703120, income_19: 0}
assert equal ($reg.2 | select ip_id invoice_no kpir_lp revenue costs cost_a nexus qualified_income) {ip_id: 'm#2001', invoice_no: 'FV/1/10/2026', kpir_lp: 11, revenue: 4000, costs: 0, cost_a: 0, nexus: 10000, qualified_income: 4000}
assert equal ($reg | where row == non-ip | get 0 | select revenue costs income_19) {revenue: 509500, costs: 30240, income_19: 479260}
assert equal ($reg | last | select revenue costs income cost_a qualified_income income_19) {revenue: 2017500, costs: 120000, income: 1897500, cost_a: 52360, qualified_income: 1418240, income_19: 479260}
assert equal ($nov.ytd | select rd_prs applied_pct revenue_all revenue_ip cum_revenue_ip cum_income_19) {rd_prs: 2, applied_pct: '74.8', revenue_all: 2017500, revenue_ip: 1508000, cum_revenue_ip: 3108000, cum_income_19: 855260}
let csv = (register-csv-rows '2026-11' $reg)
assert equal ($csv.0 | select revenue cost_b nexus) {revenue: '7480.00', cost_b: '0.00', nexus: '1.0000'}
assert equal ($csv | where row == non-ip | get 0 | select cost_a cost_b nexus) {cost_a: '', cost_b: '', nexus: ''}

# Zero month: a first row has no nexus, a later row keeps the nexus of its IP.
let dec = (build-month {
  month: '2026-12', applied: 800, invoice_no: 'FV/1/12/2026', invoice_lp: 9
  ips: [[ip_id ip_name]; ['m#2201' F]]
  revenue: [{kpir_lp: 9, revenue_type: invoice, source_invoice: '', amount: 2000000} {kpir_lp: 14, revenue_type: fx-invoice, source_invoice: 'FV/1/11/2026', amount: 9000}]
  costs: [{cost_type: health, amount: 50000}]
  sources: {'FV/1/11/2026': {applied: 748, ips: [[ip_id ip_name nexus]; ['m#2101' D 10000] ['m#2102' E 10000]]}}
  prior_ytd: null
})
assert equal ($dec.register.0 | select nexus qualified_income income_19) {nexus: null, qualified_income: 0, income_19: 1560000}
assert equal ($dec.register.1 | select revenue nexus qualified_income) {revenue: 3366, nexus: 10000, qualified_income: 3366}
assert equal ($dec.register | last | select revenue qualified_income income_19) {revenue: 2009000, qualified_income: 6732, income_19: 1952268}

let none = (build-month {month: '2027-01', applied: 800, invoice_no: 'FV/1', invoice_lp: 1, ips: [], revenue: [{kpir_lp: 1, revenue_type: invoice, source_invoice: '', amount: 100000}], costs: [], sources: {}, prior_ytd: null})
assert equal ($none.register | get row) [non-ip total]
assert equal ($none.register | last | select revenue income_19) {revenue: 100000, income_19: 100000}
