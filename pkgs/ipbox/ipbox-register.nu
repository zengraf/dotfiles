use lib.nu *

const base_cols = [month ip_id share_pct rd_prs total_prs invoice_pl invoice_en]
const month_cols = [non_code_time_pct rd_line_share_pct ceiling_pct applied_pct time_report_sha256 invoice_no]
const tag_cols = [month kpir_lp side date doc_no vendor description type source_invoice]

def main [] { help main }

def fail [msg: string] { error make --unspanned {msg: $msg} }

def read-csv [path: path] { open --raw $path | from csv --no-infer }

def month-row [repo: path, month: string] {
  let row = (read-csv ($repo | path join months.csv) | where month == $month | get 0?)
  if $row == null { fail $"months.csv has no row for ($month)" }
  $row
}

def upsert-month [repo: path, month: string, patch: record] {
  let path = ($repo | path join months.csv)
  let rows = (if ($path | path exists) { read-csv $path } else { [] })
  let cols = ($base_cols | append ($rows | columns) | append $month_cols | uniq)
  let merged = (if ($rows | any {|r| $r.month == $month }) {
    $rows | each {|r| if $r.month == $month { $r | merge $patch } else { $r } }
  } else {
    $rows | append ({month: $month} | merge $patch)
  })
  $merged | each {|r| $cols | reduce --fold {} {|c, acc| $acc | insert $c ($r | get --optional $c | default '') } } | to csv | save -f $path
}

def read-kpir [xlsx: path] {
  let rows = (open --raw $xlsx | from xlsx --noheaders | values | first | each { values })
  {entries: (kpir-entries $rows), sum: (kpir-month-sum $rows)}
}

def previous-month [month: string] {
  ($"($month)-01" | into datetime) - 1day | format date '%Y-%m'
}

def fixed-share [repo: path, month: string, given: any] {
  let path = ($repo | path join months.csv)
  let year = ($month | str substring 0..<4)
  let known = (if ($path | path exists) { read-csv $path | where {|r| ($r.month | str substring 0..<4) == $year } | each { $in.share_pct | parse-tenths } | uniq } else { [] })
  if ($known | length) > 1 { fail $"months.csv holds more than one share_pct in ($year)" }
  if ($known | is-empty) {
    if $given == null { fail "give --share-pct for the first month of a tax year" }
    return ($given | parse-tenths)
  }
  if $given != null and ($given | parse-tenths) != $known.0 { fail $"the IP part percent stays fixed for a tax year. months.csv has ($known.0 | fmt-tenths)" }
  $known.0
}

# Write the months.csv row of <month>: PR counts, invoice text, ceiling, and
# applied IP part percent, with the hash of the time record export.
def "main ceiling" [repo: path, month: string, --non-code-pct: string, --time-report: path, --share-pct: string] {
  if $non_code_pct == null or $time_report == null { fail "give --non-code-pct and --time-report" }
  let fixed = (fixed-share $repo $month $share_pct)
  let dir = ($repo | path join $month)
  let all = (read-csv ($dir | path join log.csv))
  let log = ($all | where reason != pre-contract | each {|r|
    $r | insert lines (open --raw ($dir | path join $r.patch) | decode utf-8 | patch-lines)
  })
  let rd = ($log | where class == rd)
  let rd_lines = ($rd | get lines | append 0 | math sum)
  let all_lines = ($log | get lines | append 0 | math sum)
  let non_code = ($non_code_pct | parse-tenths)
  let ceiling = (ceiling-tenths $non_code $rd_lines $all_lines)
  let applied = ([$fixed $ceiling] | math min)
  let invoice = (open --raw ($dir | path join invoice.txt) | lines)
  let line = {|prefix| $invoice | where { $in | str starts-with $prefix } | get 0? | default '' | str replace $prefix '' | str trim }
  upsert-month $repo $month {
    ip_id: ($all | get 0?.ip_id | default '')
    share_pct: ($fixed | fmt-tenths)
    rd_prs: ($rd | length)
    total_prs: ($all | length)
    invoice_pl: (do $line 'PL:')
    invoice_en: (do $line 'EN:')
    non_code_time_pct: ($non_code | fmt-tenths)
    rd_line_share_pct: (if $all_lines == 0 { '0.0' } else { ($rd_lines * 1000) // $all_lines | fmt-tenths })
    ceiling_pct: ($ceiling | fmt-tenths)
    applied_pct: ($applied | fmt-tenths)
    time_report_sha256: (open --raw $time_report | hash sha256)
  }
  print $"($month): ($rd | length) R&D PRs of ($all | length), ceiling ($ceiling | fmt-tenths)%, applied ($applied | fmt-tenths)%"
}

# List the KPiR entries of <month> without amounts and write <month>/kpir-tags.csv.
# A type that the file already holds stays. `[vendors]` in ipbox.toml maps a vendor name to a cost type.
def "main entries" [repo: path, month: string, xlsx: path] {
  let path = ($repo | path join $month kpir-tags.csv)
  let old = (if ($path | path exists) { read-csv $path } else { [] })
  let vendors = (open ($repo | path join ipbox.toml) | get --optional vendors | default {} | items {|k, v| {k: ($k | str lowercase), v: $v} } | transpose --header-row --as-record)
  let tags = (read-kpir $xlsx | get entries | each {|e|
    let known = ($old | where kpir_lp == ($e.kpir_lp | into string) | get 0?)
    {
      month: $month, kpir_lp: $e.kpir_lp, side: $e.side, date: $e.date, doc_no: $e.doc_no, vendor: $e.vendor, description: $e.description
      type: ($known.type? | default ($vendors | get --optional ($e.vendor | str lowercase) | default (propose-type $e)))
      source_invoice: ($known.source_invoice? | default '')
    }
  })
  $tags | select ...$tag_cols | to csv | save -f $path
  $tags | reject month | table --theme none --index false --width 240 | print
  let open = ($tags | where {|t| $t.type == review or ($t.type == fx-invoice and $t.source_invoice == '') } | length)
  print $"($tags | length) entries → ($path). ($open) need a type or a source invoice."
}

def source-of [repo: path, invoice_no: string] {
  let m = (read-csv ($repo | path join months.csv) | where {|r| ($r.invoice_no? | default '') == $invoice_no } | get 0?)
  if $m == null { fail $"no month in months.csv has invoice ($invoice_no). Build the month of that invoice first." }
  let reg = ($repo | path join $m.month register.csv)
  if not ($reg | path exists) { fail $"($reg) is missing. Build ($m.month) first." }
  let rows = (read-csv $reg)
  let lp = ($rows | where row == total | get 0.kpir_lp)
  {
    applied: ($m.applied_pct | parse-tenths)
    ips: ($rows | where row == ip and invoice_no == $invoice_no and kpir_lp == $lp | each {|r| {ip_id: $r.ip_id, ip_name: $r.ip_name, nexus: ($r.nexus | parse-nexus)} })
  }
}

# Build revenue.csv, costs.csv, register.csv, ytd.csv, and SHA256SUMS.fin of
# <month> from the KPiR export. Prints checks only, never an amount.
def "main build" [repo: path, month: string, xlsx: path] {
  let dir = ($repo | path join $month)
  let kpir = (read-kpir $xlsx)
  let tags_path = ($dir | path join kpir-tags.csv)
  if not ($tags_path | path exists) { fail $"($tags_path) is missing. Run `ipbox-register entries` first." }
  let tags = (read-csv $tags_path)
  let entries = ($kpir.entries | each {|e|
    let t = ($tags | where kpir_lp == ($e.kpir_lp | into string) and side == $e.side | get 0?)
    if $t == null { fail $"KPiR entry ($e.kpir_lp) has no row in kpir-tags.csv. Run `ipbox-register entries` again." }
    let allowed = (if $e.side == revenue { $revenue_types } else { $cost_types })
    if $t.type not-in $allowed { fail $"KPiR entry ($e.kpir_lp): type '($t.type)' is not one of ($allowed | str join ', ')" }
    if $t.type == fx-invoice and $t.source_invoice == '' { fail $"KPiR entry ($e.kpir_lp): fx-invoice needs a source_invoice" }
    $e | merge {type: $t.type, source_invoice: $t.source_invoice}
  })
  let invoices = ($entries | where type == invoice)
  if ($invoices | length) != 1 { fail $"($month) needs exactly one entry of type invoice, found ($invoices | length)" }
  let invoice = $invoices.0

  let m = (month-row $repo $month)
  if ($m.applied_pct? | default '') == '' { fail $"months.csv has no applied_pct for ($month). Run `ipbox-register ceiling` first." }
  upsert-month $repo $month {invoice_no: $invoice.doc_no}

  let ips = (read-csv ($dir | path join log.csv) | where class == rd | each {|r|
    {ip_id: $"($r.repo | path basename)#($r.number)", ip_name: $r.title_pl}
  })
  let revenue = ($entries | where side == revenue | each {|e|
    {kpir_lp: $e.kpir_lp, date: $e.date, doc_no: $e.doc_no, revenue_type: $e.type, source_invoice: $e.source_invoice, amount: $e.amount}
  })
  let costs = ($entries | where side == cost | each {|e|
    {kpir_lp: $e.kpir_lp, date: $e.date, vendor: $e.vendor, cost_type: $e.type, amount: $e.amount}
  })
  let sources = ($revenue | where revenue_type == fx-invoice | get source_invoice | uniq
    | reduce --fold {} {|s, acc| $acc | insert $s (source-of $repo $s) })

  let prev = (previous-month $month)
  let prev_ytd = ($repo | path join $prev ytd.csv)
  let same_year = ($prev | str substring 0..<4) == ($month | str substring 0..<4)
  if $same_year and ($repo | path join $prev | path exists) and not ($prev_ytd | path exists) { fail $"($prev_ytd) is missing. Build ($prev) first." }
  let prior_rows = (if $same_year and ($prev_ytd | path exists) { read-csv $prev_ytd } else { [] })
  let prior = (if ($prior_rows | is-empty) { null } else {
    $prior_rows | last | transpose k v | where k =~ '^cum_' | each {|c| {k: $c.k, v: ($c.v | parse-amount)} } | transpose --header-row --as-record
  })

  let out = (build-month {
    month: $month, applied: ($m.applied_pct | parse-tenths), invoice_no: $invoice.doc_no, invoice_lp: $invoice.kpir_lp
    ips: $ips, revenue: $revenue, costs: $costs, sources: $sources, prior_ytd: $prior
  })

  $revenue | each {|r| {month: $month} | merge $r | update amount { fmt-amount } } | to csv | save -f ($dir | path join revenue.csv)
  $costs | each {|c|
    {month: $month, kpir_lp: $c.kpir_lp, date: $c.date, vendor: $c.vendor, cost_type: $c.cost_type, letter_a: (if $c.cost_type in $letter_a { 'yes' } else { 'no' }), amount: ($c.amount | fmt-amount)}
  } | to csv | save -f ($dir | path join costs.csv)
  register-csv-rows $month $out.register | to csv | save -f ($dir | path join register.csv)
  let ytd_row = ($out.ytd | items {|k, v| {k: $k, v: (if $k in [month rd_prs applied_pct] { $v } else { $v | fmt-amount })} } | transpose --header-row --as-record)
  $prior_rows | append $ytd_row | to csv | save -f ($dir | path join ytd.csv)

  if not ($dir | path join SHA256SUMS | path exists) { fail $"($dir | path join SHA256SUMS) is missing. The work manifest comes first." }
  # months.csv changes each month. The manifest hashes a copy in the month folder, so `shasum -c` of an old month still passes.
  cp ($repo | path join months.csv) ($dir | path join months.csv)
  let files = [revenue.csv costs.csv register.csv ytd.csv kpir-tags.csv months.csv SHA256SUMS]
  $files | each {|f| $"(open --raw ($dir | path join $f) | hash sha256)  ($f)" } | str join "\n" | $"($in)\n" | save -f ($dir | path join SHA256SUMS.fin)

  let total = ($out.register | last)
  let check = {|name, ours, theirs| if $theirs == null { $"($name): no 'Suma miesiąca' row in the export" } else if $ours == $theirs { $"($name): agrees with the KPiR" } else { $"($name): DIFFERS from the KPiR" } }
  print $"($month): ($revenue | length) revenue entries, ($costs | length) cost entries, ($ips | length) first rows, (($out.register | where row == ip | length) - ($ips | length)) later rows"
  print (do $check 'total revenue' $total.revenue $kpir.sum.revenue?)
  print (do $check 'total costs' $total.costs $kpir.sum.costs?)
  print $"zero month: (($ips | is-not-empty) and $total.cost_a == 0)"
  print $"($files | length) files hashed into ($dir | path join SHA256SUMS.fin)"
  if $kpir.sum != null and ($total.revenue != $kpir.sum.revenue or $total.costs != $kpir.sum.costs) { exit 1 }
}
