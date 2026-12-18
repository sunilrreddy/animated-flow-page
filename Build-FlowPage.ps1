<#
.SYNOPSIS
    Builds one self-contained animated flow page (boxes, arrows, status tiles, replay) from a small JSON spec.

.DESCRIPTION
    Purpose : Builds a monitor page for any process. The caller lists the boxes, where each one sits
              (lane, column, row), its status and times, and the arrows between them. This script works out the
              coordinates and arrow paths, fills assets\template.html and writes one HTML file with no outside
              resources. It reads only the spec file. It does not connect to any server and does not publish.
    Author  : <author>
    Date    : 12/18/2026
    CHG/INC : n/a

.EXAMPLE
    .\Build-FlowPage.ps1 -Spec .\assets\sample-spec.json -OutFile .\sample.html
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Spec,
    [Parameter(Mandatory = $true)][string]$OutFile,
    [string]$Template = (Join-Path $PSScriptRoot 'assets\template.html')
)
$ErrorActionPreference = 'Stop'
$s = Get-Content $Spec -Raw -Encoding UTF8 | ConvertFrom-Json

# ---------------------------------------------------------------- layout constants
$nodeW = 204; $nodeH = 106; $termH = 48; $colPitch = 246; $rowPitch = 124; $mx = 36; $laneTop = 34; $laneGap = 58

function Get-Date2($v) { if ("$v" -eq '') { return $null }; [datetime]::Parse("$v", [Globalization.CultureInfo]::InvariantCulture) }
function Format-Time($d) { if ($d) { $d.ToString('M/d h:mm tt') } else { '' } }
function Format-Span($a, $b) {
    if (-not $a -or -not $b) { return '' }
    $m = [math]::Round(($b - $a).TotalMinutes)
    if ($m -lt 1) { '<1 min' } elseif ($m -lt 60) { "$m min" } else { '{0} h {1} min' -f [math]::Floor($m / 60), ($m % 60) }
}
function Enc($t) { [System.Net.WebUtility]::HtmlEncode("$t") }
$statusText = [ordered]@{ Success = 'Success'; Executing = 'Running'; Error = 'Error'; Halted = 'Halted'; Waiting = 'Waiting'; Warning = 'Warning'
    NotRun = 'Not run'; Planned = 'Planned'; Built = 'Built, not live'; Canceled = 'Canceled'; NotDue = 'Not due'; Off = 'Schedule off'; Monthly = 'Monthly' }

# ---------------------------------------------------------------- lanes
$laneTitles = @($s.lanes)
$lanes = New-Object System.Collections.Generic.List[object]; $laneY = @{}
$y = 10
for ($i = 0; $i -lt $laneTitles.Count; $i++) {
    $rows = @($s.nodes | Where-Object { [int]$_.lane -eq $i } | ForEach-Object { [double]$_.row })
    $maxRow = if ($rows.Count) { [math]::Ceiling(($rows | Measure-Object -Maximum).Maximum) } else { 0 }
    $h = $laneTop + $maxRow * $rowPitch + $nodeH + 12
    $laneY[$i] = $y; $lanes.Add(@{ y = $y; t = "$($laneTitles[$i])"; h = $h }); $y += $h + $laneGap
}
$pageH = $y - $laneGap + 10
$maxCol = [math]::Ceiling((@($s.nodes | ForEach-Object { [double]$_.col }) | Measure-Object -Maximum).Maximum)
$pageW = 2 * $mx + $maxCol * $colPitch + $nodeW

# ---------------------------------------------------------------- boxes
$nodes = New-Object System.Collections.Generic.List[object]; $det = @{}; $pos = @{}; $starts = @()
foreach ($n in $s.nodes) {
    $term = [bool]$n.term
    $a = Get-Date2 $n.start; $b = Get-Date2 $n.end
    if ($a) { $starts += $a }
    $st = if ("$($n.status)" -ne '') { "$($n.status)" } elseif ($term) { '' } else { 'NotRun' }
    if ($st -and -not $statusText.Contains($st)) { throw "Box '$($n.id)': status '$st' is not one of: $($statusText.Keys -join ', ')" }
    $jobs = @($n.jobs | Where-Object { $_ })
    $l2 = if ("$($n.line2)" -ne '') { "$($n.line2)" } elseif ($a -and $b) { '{0} to {1}' -f (Format-Time $a), $b.ToString('h:mm tt') } elseif ($a) { 'Since ' + $a.ToString('h:mm tt') } else { '' }
    $l3 = if ("$($n.line3)" -ne '') { "$($n.line3)" } else { (@((Format-Span $a $b), $(if ($jobs.Count -eq 1) { '1 step' } elseif ($jobs.Count) { "$($jobs.Count) steps" })) | Where-Object { $_ }) -join ' · ' }
    $h = if ($term) { $termH } else { $nodeH }
    $x = $mx + [double]$n.col * $colPitch
    $yy = $laneY[[int]$n.lane] + $laneTop + [double]$n.row * $rowPitch + $(if ($term) { ($nodeH - $termH) / 2 } else { 0 })
    $pos["$($n.id)"] = @{ x = $x; y = $yy; w = $nodeW; h = $h }
    $bad = @($jobs | Where-Object { "$($_.status)" -in 'Error', 'Halted' }).Count
    $nodes.Add(@{ id = "$($n.id)"; x = $x; y = $yy; w = $nodeW; h = $h; t = "$($n.title)"; code = "$($n.code)"; st = $st; l2 = $l2; l3 = $l3
            s = $(if ($a) { $a.ToString('yyyy-MM-ddTHH:mm:ss') } else { '' }); e = $(if ($b) { $b.ToString('yyyy-MM-ddTHH:mm:ss') } else { '' })
            prog = $(if ($null -ne $n.progress) { [double]$n.progress } else { $null }); term = $term; rep = [bool]$n.repeats; iss = $bad; off = $false })
    $rowsOut = New-Object System.Collections.Generic.List[object]
    foreach ($j in $jobs) {
        $ja = Get-Date2 $j.start; $jb = Get-Date2 $j.end
        $rowsOut.Add(@{ s = "$($j.step)"; n = "$($j.name)"; f = "$($j.name)"; st = $(if ("$($j.status)" -ne '') { "$($j.status)" } else { 'NotRun' })
                a = (Format-Time $ja); e = (Format-Time $jb); d = (Format-Span $ja $jb); nd = "$($j.agent)"; ps = ''; fs = '' })
    }
    $det["$($n.id)"] = @{ t = "$($n.title)"; c = "$($n.code)"; lane = "$($laneTitles[[int]$n.lane])"; l = ((@($l2, $l3) | Where-Object { $_ }) -join ' · ')
        s = $(if ($term) { 'File source or destination' } else { $statusText[$st] }); d = "$($n.description)"; j = $rowsOut.ToArray(); i = @($n.notes | Where-Object { $_ } | ForEach-Object { "$_" }) }
}

# ---------------------------------------------------------------- arrows
$edges = New-Object System.Collections.Generic.List[object]; $ev = @{}
foreach ($e in $s.edges) {
    $f = $pos["$($e.from)"]; $t = $pos["$($e.to)"]
    if (-not $f -or -not $t) { throw "Arrow $($e.from) to $($e.to): one of the boxes is not in nodes." }
    $k = if ("$($e.kind)" -ne '') { "$($e.kind)" } else { 'dep' }
    if ($k -notin 'dep', 'data', 'seq', 'plan') { throw "Arrow $($e.from) to $($e.to): kind '$k' must be dep, data, seq or plan." }
    if ([math]::Abs($f.x - $t.x) -lt 1) {
        $cx = $f.x + $nodeW / 2
        $d = if ($t.y -gt $f.y) { 'M{0},{1} L{0},{2}' -f $cx, ($f.y + $f.h), ($t.y - 3) } else { 'M{0},{1} L{0},{2}' -f $cx, $f.y, ($t.y + $t.h + 3) }
    }
    else {
        $y1 = $f.y + $f.h / 2; $y2 = $t.y + $t.h / 2
        if ($t.x -gt $f.x) { $x1 = $f.x + $nodeW; $x2 = $t.x - 3 } else { $x1 = $f.x; $x2 = $t.x + $nodeW + 3 }
        $m = ($x1 + $x2) / 2
        $d = 'M{0},{1} C{2},{1} {2},{3} {4},{3}' -f $x1, $y1, $m, $y2, $x2
    }
    $edges.Add(@{ f = "$($e.from)"; t = "$($e.to)"; k = $k; d = $d })
    $ev["$($e.from)>$($e.to)"] = if ("$($e.evidence)" -ne '') { "$($e.evidence)" } elseif ($k -eq 'data') { 'Data hand-off' } elseif ($k -eq 'plan') { 'Planned' } else { 'Runs after' }
}

# ---------------------------------------------------------------- the model the page reads
$now = Get-Date
$to = if ("$($s.to)" -ne '') { Get-Date2 $s.to } else { $now }
$from = if ("$($s.from)" -ne '') { Get-Date2 $s.from } elseif ($starts.Count) { ($starts | Sort-Object | Select-Object -First 1).AddMinutes(-10) } else { $to.AddHours(-24) }
$model = @{ w = $pageW; h = $pageH; mx = $mx; from = $from.ToString('yyyy-MM-ddTHH:mm:ss'); to = $to.ToString('yyyy-MM-ddTHH:mm:ss')
    built = $(if ("$($s.updated)" -ne '') { "$($s.updated)" } else { Format-Time $now })
    nodes = $nodes.ToArray(); edges = $edges.ToArray(); lanes = $lanes.ToArray(); det = $det; ev = $ev; stx = $statusText
    tiles = @($s.tiles | Where-Object { $_ } | ForEach-Object { @{ l = "$($_.label)"; v = "$($_.value)"; s = "$($_.sub)"; st = "$($_.status)" } }) }
if ($s.history -and "$($s.history.href)" -ne '') { $model.hist = @{ href = "$($s.history.href)"; label = "$($s.history.label)" } }
$json = $model | ConvertTo-Json -Depth 8 -Compress

# ---------------------------------------------------------------- fill the template
$help = @($s.help | Where-Object { $_ })
if (-not $help.Count) { $help = @('Each box is one step. Its color is the status of the last run.', 'Select a box for its details. Replay plays the runs back in order.') }
$html = [IO.File]::ReadAllText($Template)
$html = $html.Replace('{{TITLE}}', (Enc $s.title)).Replace('{{EYEBROW}}', (Enc $s.eyebrow)).Replace('{{FOOTER}}', (Enc $s.footer))
$html = $html.Replace('{{LEGEND_DEP}}', (Enc $(if ("$($s.legendDep)" -ne '') { $s.legendDep } else { 'Runs after' }))).Replace('{{LEGEND_DATA}}', (Enc $(if ("$($s.legendData)" -ne '') { $s.legendData } else { 'Data hand-off' })))
$html = $html.Replace('{{HELP}}', (($help | ForEach-Object { '    <li>' + (Enc $_) + '</li>' }) -join "`r`n"))
if ($html -notlike '*/*__DATA__*/null*') { throw "The template has no data line (/*__DATA__*/null): $Template" }
$html = $html.Replace('/*__DATA__*/null', $json)

# Nothing that looks like a credential goes into a page that may be shared.
if ($html -match 'password|passwd|pwd=|secret|apikey') { throw 'Possible credential text in the page. Not written.' }
[IO.File]::WriteAllText($OutFile, $html, (New-Object System.Text.UTF8Encoding($false)))
Get-Item $OutFile | Select-Object FullName, Length, LastWriteTime
