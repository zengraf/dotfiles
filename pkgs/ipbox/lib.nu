# Acronyms that look like ticket keys. SHA-256 and UTF-8 appear in PR bodies.
const not_tickets = [UTF SHA MD5 CRC HMAC ISO RFC IEEE CVE PKCS HTTP HTTPS TLS SSL RSA AES RS EIA USB PCI IPV ES X]

const lockfiles = [package-lock.json yarn.lock pnpm-lock.yaml Gemfile.lock Cargo.lock flake.lock poetry.lock uv.lock go.sum composer.lock mix.lock]

export def month-range [month: string] {
  let m = ($month | parse --regex '^(?<y>\d{4})-(?<m>\d{2})$' | get 0?)
  if $m == null { error make {msg: $"month must be YYYY-MM, got ($month)"} }
  let y = ($m.y | into int)
  let mo = ($m.m | into int)
  if $mo < 1 or $mo > 12 { error make {msg: $"month out of range: ($month)"} }
  let next = (if $mo == 12 { {y: ($y + 1), m: 1} } else { {y: $y, m: ($mo + 1)} })
  let next_start = $"($next.y)-($next.m | fill --alignment right --character '0' --width 2)-01"
  {start: $"($month)-01", end: (($next_start | into datetime) - 1day | format date '%Y-%m-%d')}
}

export def ticket-id [...texts: string] {
  $texts | str join "\n"
  | parse --regex '(?<id>\b[A-Z][A-Z0-9]{1,9}-\d+\b)'
  | get id
  | where { ($in | split row '-' | first) not-in $not_tickets }
  | get 0?
}

export def slug [] {
  str lowercase | str replace --all --regex '[^a-z0-9]+' '-' | str trim --char '-'
}

export def patch-name [idx: int, repo: string, title: string] {
  let n = ($idx | fill --alignment right --character '0' --width 3)
  $"($n)_($repo | slug)_($title | slug | str substring 0..<60 | str trim --char '-').patch"
}

export def is-thin [body: string] {
  ($body | split words | length) < 40
}

def config-path [] {
  $in =~ '^(\.github/|\.gitlab-ci|\.circleci/|Dockerfile|\.dockerignore|\.editorconfig|\.prettierrc|\.eslintrc|\.rubocop|\.gitignore|\.tool-versions|renovate\.json|dependabot\.yml)'
}

def doc-path [] {
  $in =~ '(?i)(^docs?/|\.md$|^LICENSE|^CHANGELOG)'
}

# Returns {class: rd | non-rd | review, reason}. `review` means the heuristic
# cannot tell routine from design work. The model and the user decide.
export def classify [pr: record] {
  let title = $pr.title
  let labels = ($pr.labels | each { str lowercase })
  let files = $pr.files
  let prefix = ($title | parse --regex '^(?<t>chore|build|ci|style|docs|deps|test|fix|revert)(\(.*?\))?!?:' | get t.0?)
  let lock_only = ($files | is-not-empty) and ($files | all { ($in | path basename) in $lockfiles })
  let config_only = ($files | is-not-empty) and ($files | all { ($in | config-path) or (($in | path basename) in $lockfiles) })
  let docs_only = ($files | is-not-empty) and ($files | all { $in | doc-path })

  if ($title =~ '(?i)^revert\b') or $prefix == revert { return {class: non-rd, reason: revert} }
  if ($labels | any { $in in [dependencies deps dependabot renovate] }) or $lock_only { return {class: non-rd, reason: deps} }
  if ($title =~ '(?i)\b(bump|upgrade|update)\b.*(\bdependenc|\bversion\b|\bto v?\d)') { return {class: non-rd, reason: deps} }
  if $prefix in [chore build test] or ($labels | any { $in in [chore maintenance] }) { return {class: non-rd, reason: chore} }
  if $prefix == ci or $config_only or ($labels | any { $in in [ci infrastructure] }) { return {class: non-rd, reason: ci} }
  if $prefix == style { return {class: non-rd, reason: style} }
  if $prefix == docs or $docs_only or ($labels | any { $in in [documentation docs] }) { return {class: non-rd, reason: docs} }
  if $prefix == fix or ($title =~ '(?i)^(fix|hotfix|bugfix)\b') or ($labels | any { $in in [bug bugfix] }) { return {class: review, reason: bugfix} }
  {class: rd, reason: feature}
}

export const letter_a = [software internet phone accounting hardware courses zus-social]
export const cost_types = [software internet phone accounting hardware courses zus-social health other]
export const revenue_types = [invoice fx-invoice fx-own bank other]

# Amounts are integer grosze everywhere. Float PLN drifts in the 1/n split.
export def parse-amount []: any -> any {
  let v = $in
  if $v == null { return null }
  if ($v | describe) in [float int] { return (($v * 100) | math round | into int) }
  let s = ($v | into string | str replace --all --regex '[\s\x{a0}\x{202f}]' '' | str replace ',' '.')
  if $s == '' { null } else { ($s | into float) * 100 | math round | into int }
}

export def fmt-amount []: int -> string {
  let v = $in
  let a = ($v | math abs)
  $"(if $v < 0 { '-' } else { '' })($a // 100).($a mod 100 | into string | fill --alignment right --character '0' --width 2)"
}

export def parse-tenths []: any -> int {
  ($in | into string | str replace ',' '.' | into float) * 10 | math round | into int
}

export def fmt-tenths []: int -> string {
  $"($in // 10).($in mod 10)"
}

export def fmt-nexus []: any -> string {
  let n = $in
  if $n == null { '' } else { $"($n // 10000).($n mod 10000 | into string | fill --alignment right --character '0' --width 4)" }
}

export def parse-nexus []: any -> any {
  let s = ($in | default '' | into string | str trim)
  if $s == '' { null } else { ($s | into float) * 10000 | math round | into int }
}

export def pct-share [amount: int, tenths: int] {
  let a = ($amount | math abs)
  let r = (($a * $tenths + 500) // 1000)
  if $amount < 0 { 0 - $r } else { $r }
}

export def split-even [total: int, n: int] {
  if $n == 0 { return [] }
  let a = ($total | math abs)
  let part = ($a // $n)
  let parts = (1..$n | each {|i| if $i == $n { $a - $part * ($n - 1) } else { $part } })
  if $total < 0 { $parts | each { 0 - $in } } else { $parts }
}

# `git format-patch` text: file headers (+++, ---), the --- line under each commit
# message, and the "-- " signature line also start with + or -.
export def patch-lines []: string -> int {
  lines | where {|l| ($l =~ '^[+-]') and ($l !~ '^(\+\+\+|---)( |$)') and ($l != '-- ') } | length
}

export def ceiling-tenths [non_code_tenths: int, rd_lines: int, all_lines: int] {
  if $all_lines == 0 { 0 } else { ((1000 - $non_code_tenths) * $rd_lines) // $all_lines }
}

def cell [row: list<any>, i: int] {
  let v = ($row | get --optional $i)
  if $v == null { return '' }
  if ($v | describe) == float and ($v | math round) == $v { return ($v | into int | into string) }
  $v | into string | str trim
}

# enova365 KPiR sheet: one entry takes three rows. Header and total rows also
# have text in column A, so an entry needs a numeric Lp. and a date in column C.
export def kpir-entries [rows: list<any>] {
  $rows | enumerate | each {|e|
    let r = $e.item
    let lp = (cell $r 0)
    let date = (cell $r 2 | parse --regex '^(?<d>\d{2})\.(?<m>\d{2})\.(?<y>\d{4})$' | get 0?)
    if $lp =~ '^\d+$' and $date != null {
      let r1 = ($rows | get --optional ($e.index + 1) | default [])
      let r2 = ($rows | get --optional ($e.index + 2) | default [])
      let sales = ($r | get --optional 5 | parse-amount)
      let other = ($r | get --optional 6 | parse-amount)
      let cost = ($r | get --optional 17 | parse-amount)
      let kind = (
        if $sales != null { {side: revenue, column: sales, amount: $sales} }
        else if $other != null { {side: revenue, column: other, amount: $other} }
        else if $cost != null { {side: cost, column: cost, amount: $cost} }
        else { error make --unspanned {msg: $"KPiR entry ($lp) has no amount in columns F, G, or R"} }
      )
      {
        kpir_lp: ($lp | into int)
        date: $"($date.y)-($date.m)-($date.d)"
        doc_no: (cell $r2 2)
        vendor: (cell $r1 3)
        description: (cell $r 4)
      } | merge $kind
    }
  } | compact
}

export def kpir-month-sum [rows: list<any>] {
  let r = ($rows | where {|r| (cell $r 0) =~ '^Suma miesi' } | get 0?)
  if $r == null { null } else { {revenue: ($r | get 11 | parse-amount), costs: ($r | get 17 | parse-amount)} }
}

export def propose-type [entry: record] {
  let d = ($entry.description | str lowercase)
  if $entry.side == revenue {
    if $entry.column == sales { 'invoice' } else if $d =~ 'różnice kursowe' { 'fx-invoice' } else if $d =~ 'bank|odsetk' { 'bank' } else { 'review' }
  } else {
    if $d =~ 'księgow' { 'accounting' } else if $d =~ 'składka zdrowotna' { 'health' } else if $d =~ 'różnice kursowe|prowizj|najem' { 'other' } else { 'review' }
  }
}

def nexus-e4 [a: int] {
  if $a > 0 { [10000 (($a * 13000) // $a)] | math min } else { null }
}

def qualified [income: int, nexus: any] {
  if $nexus == null { 0 } else { (([$income 0] | math max) * $nexus + 5000) // 10000 }
}

export def build-month [ctx: record] {
  let n = ($ctx.ips | length)
  let invoice = ($ctx.revenue | where revenue_type == invoice | get amount | math sum)
  let revenue_all = ($ctx.revenue | get amount | append 0 | math sum)
  let costs_all = ($ctx.costs | get amount | append 0 | math sum)
  let a_all = ($ctx.costs | where cost_type in $letter_a | get amount | append 0 | math sum)
  let rev = (split-even (pct-share $invoice $ctx.applied) $n)
  let cst = (split-even (pct-share $costs_all $ctx.applied) $n)
  let a = (split-even (pct-share $a_all $ctx.applied) $n)

  let first = ($ctx.ips | enumerate | each {|e|
    let i = $e.index
    let income = ($rev | get $i) - ($cst | get $i)
    let nexus = (nexus-e4 ($a | get $i))
    let qi = (qualified $income $nexus)
    {row: ip, ip_id: $e.item.ip_id, ip_name: $e.item.ip_name, invoice_no: $ctx.invoice_no, kpir_lp: $ctx.invoice_lp,
     revenue: ($rev | get $i), costs: ($cst | get $i), income: $income, cost_a: ($a | get $i), nexus: $nexus, qualified_income: $qi, income_19: ($income - $qi)}
  })

  let later = ($ctx.revenue | where revenue_type == fx-invoice | each {|fx|
    let src = ($ctx.sources | get $fx.source_invoice)
    let parts = (split-even (pct-share $fx.amount $src.applied) ($src.ips | length))
    $src.ips | enumerate | each {|e|
      let r = ($parts | get $e.index)
      # A later row has no costs. It takes the nexus of the first row of its IP, or the zero-month rule sends it to 19%.
      let qi = (qualified $r $e.item.nexus)
      {row: ip, ip_id: $e.item.ip_id, ip_name: $e.item.ip_name, invoice_no: $fx.source_invoice, kpir_lp: $fx.kpir_lp,
       revenue: $r, costs: 0, income: $r, cost_a: 0, nexus: $e.item.nexus, qualified_income: $qi, income_19: ($r - $qi)}
    }
  } | flatten)

  let ip = ($first | append $later)
  let sum = {|rows, col| $rows | get $col | append 0 | math sum }
  let nr = $revenue_all - (do $sum $ip revenue)
  let nc = $costs_all - (do $sum $ip costs)
  let non_ip = {row: non-ip, ip_id: '', ip_name: '', invoice_no: $ctx.invoice_no, kpir_lp: $ctx.invoice_lp,
    revenue: $nr, costs: $nc, income: ($nr - $nc), cost_a: null, nexus: null, qualified_income: 0, income_19: ($nr - $nc)}
  let body = ($ip | append $non_ip)
  let total = {row: total, ip_id: '', ip_name: '', invoice_no: $ctx.invoice_no, kpir_lp: $ctx.invoice_lp,
    revenue: (do $sum $body revenue), costs: (do $sum $body costs), income: (do $sum $body income), cost_a: (do $sum $ip cost_a),
    nexus: null, qualified_income: (do $sum $body qualified_income), income_19: (do $sum $body income_19)}

  let vals = {revenue_ip: (do $sum $ip revenue), costs_ip: (do $sum $ip costs), income_ip: (do $sum $ip income),
    cost_a: (do $sum $ip cost_a), qualified_income: (do $sum $ip qualified_income), income_19: $total.income_19}
  let cum = ($vals | items {|k, v| {k: $"cum_($k)", v: ($v + ($ctx.prior_ytd | get --optional $"cum_($k)" | default 0))} } | transpose --header-row --as-record)
  let ytd = ({month: $ctx.month, rd_prs: $n, applied_pct: ($ctx.applied | fmt-tenths), revenue_all: $revenue_all, revenue_ip: $vals.revenue_ip,
    costs_all: $costs_all} | merge ($vals | reject revenue_ip) | merge $cum)

  {register: ($body | append $total), ytd: $ytd}
}

export def register-csv-rows [month: string, rows: list<any>] {
  $rows | each {|r|
    let money = {|v| if $v == null { '' } else { $v | fmt-amount } }
    let zero = (if $r.row == non-ip { '' } else { '0.00' })
    {month: $month, row: $r.row, ip_id: $r.ip_id, ip_name: $r.ip_name, invoice_no: $r.invoice_no, kpir_lp: $r.kpir_lp,
     revenue: (do $money $r.revenue), costs: (do $money $r.costs), income: (do $money $r.income), cost_a: (do $money $r.cost_a),
     cost_b: $zero, cost_c: $zero, cost_d: $zero, nexus: ($r.nexus | fmt-nexus), qualified_income: (do $money $r.qualified_income), income_19: (do $money $r.income_19)}
  }
}
