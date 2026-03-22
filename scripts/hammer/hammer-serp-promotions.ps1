# hammer-serp-promotions.ps1 — SERP Promotions v1 hammer tests
# Dot-sourced by api-hammer.ps1. Inherits $Headers, $OtherHeaders, $Base, Hammer-Section, Hammer-Record.
#
# Endpoint: GET /api/seo/keyword-targets/:id/serp-promotions
#
# 35 test cases across 9 categories. All seeded via POST /api/seo/serp-snapshots.
# Grounded by: docs/systems/veda/search-intelligence/serp-promotions-hammer-story.md

Hammer-Section "SERP PROMOTIONS V1 TESTS"

$spRunId = (Get-Date).Ticks
$spRoute = "/api/seo/keyword-targets"

# ── Query strings (unique per run) ────────────────────────────────────────────
$spMainQuery   = "sp-main-$spRunId"
$spAbsentQuery = "sp-absent-$spRunId"
$spFs04Query   = "sp-fs04-$spRunId"
$spFp07Query   = "sp-fp07-$spRunId"
$spEc01Query   = "sp-ec01-$spRunId"
$spEc02Query   = "sp-ec02-$spRunId"
$spEc03Query   = "sp-ec03-$spRunId"
$spEc05Query   = "sp-ec05-$spRunId"

# ── Timestamps ────────────────────────────────────────────────────────────────
$_now = [DateTime]::UtcNow
$_fmtIso = "yyyy-MM-ddTHH:mm:ss.fffZ"
$_ctA = $_now.AddMinutes(-5).ToString($_fmtIso)
$_ctB = $_now.AddMinutes(-15).ToString($_fmtIso)
$_ctC = $_now.AddMinutes(-25).ToString($_fmtIso)
$_ctEdge = $_now.AddMinutes(-2).ToString($_fmtIso)

# ── Shared state ──────────────────────────────────────────────────────────────
$spSeedOk     = $false
$spMainKtId   = $null
$spAbsentKtId = $null
$spFs04KtId   = $null
$spFp07KtId   = $null
$spEc01KtId   = $null
$spEc02KtId   = $null
$spEc03KtId   = $null
$spEc05KtId   = $null

# ── Helper: GET with project headers ──────────────────────────────────────────
function Invoke-SpGet {
    param([string]$Url, [hashtable]$UseHeaders = $Headers)
    $h = @{ "Content-Type" = "application/json" }
    foreach ($k in $UseHeaders.Keys) { $h[$k] = $UseHeaders[$k] }
    return Invoke-WebRequest -Uri $Url -Method GET -Headers $h -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
}

# ── Helper: POST snapshot ────────────────────────────────────────────────────
function Seed-Snapshot {
    param([string]$Query, [string]$CapturedAt, [object]$RawPayload)
    $body = @{
        query = $Query; locale = "en-US"; device = "desktop"
        capturedAt = $CapturedAt; source = "dataforseo"
        aiOverviewStatus = "absent"
        rawPayload = $RawPayload
    } | ConvertTo-Json -Depth 20 -Compress
    $h = @{ "Content-Type" = "application/json" }
    foreach ($k in $Headers.Keys) { $h[$k] = $Headers[$k] }
    $resp = Invoke-WebRequest -Uri "$Base/api/seo/serp-snapshots" -Method POST -Headers $h -Body $body -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
    return $resp.StatusCode -in @(200, 201)
}

# ==============================================================================
# SETUP: Create KeywordTargets and seed snapshots
# ==============================================================================

try {
    Write-Host "Setup: Creating SERP Promotions KeywordTargets" -NoNewline
    $kwBody = @{
        keywords = @($spMainQuery, $spAbsentQuery, $spFs04Query, $spFp07Query, $spEc01Query, $spEc02Query, $spEc03Query, $spEc05Query)
        locale = "en-US"; device = "desktop"; confirm = $true
    } | ConvertTo-Json -Depth 5 -Compress
    $h = @{ "Content-Type" = "application/json" }
    foreach ($k in $Headers.Keys) { $h[$k] = $Headers[$k] }
    $kwResp = Invoke-WebRequest -Uri "$Base/api/seo/keyword-research" -Method POST -Headers $h -Body $kwBody -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing

    if ($kwResp.StatusCode -eq 201) {
        $targets = ($kwResp.Content | ConvertFrom-Json).data.targets
        $spMainKtId   = ($targets | Where-Object { $_.query -eq $spMainQuery }   | Select-Object -First 1).id
        $spAbsentKtId = ($targets | Where-Object { $_.query -eq $spAbsentQuery } | Select-Object -First 1).id
        $spFs04KtId   = ($targets | Where-Object { $_.query -eq $spFs04Query }   | Select-Object -First 1).id
        $spFp07KtId   = ($targets | Where-Object { $_.query -eq $spFp07Query }   | Select-Object -First 1).id
        $spEc01KtId   = ($targets | Where-Object { $_.query -eq $spEc01Query }   | Select-Object -First 1).id
        $spEc02KtId   = ($targets | Where-Object { $_.query -eq $spEc02Query }   | Select-Object -First 1).id
        $spEc03KtId   = ($targets | Where-Object { $_.query -eq $spEc03Query }   | Select-Object -First 1).id
        $spEc05KtId   = ($targets | Where-Object { $_.query -eq $spEc05Query }   | Select-Object -First 1).id
        Write-Host "  OK" -ForegroundColor Cyan
    } else {
        Write-Host ("  FAIL (status=" + $kwResp.StatusCode + ")") -ForegroundColor Red
    }
} catch {
    Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red
}

# ── Seed Fixture Snapshot A (most recent, main KT) ───────────────────────────
$snapAOk = $false
if ($spMainKtId) {
    Write-Host "Setup: Seeding Fixture A (main, most recent)" -NoNewline
    $itemsA = @(
        @{ type="featured_snippet"; url="https://example-fs.com/guide"; domain="example-fs.com"; rank_absolute=1; title="Example Guide" }
        @{ type="local_pack"; rank_absolute=3 }
        @{ type="video"; url="https://www.youtube.com/watch?v=vid1"; domain="www.youtube.com"; rank_absolute=4; title="Video 1" }
        @{ type="video"; url="https://www.youtube.com/watch?v=vid2"; domain="www.youtube.com"; rank_absolute=5; title="Video 2" }
        @{ type="organic"; url="https://www.reddit.com/r/test/1"; domain="www.reddit.com"; rank_absolute=6; title="Reddit Post 1" }
        @{ type="organic"; url="https://example1.com/page"; domain="example1.com"; rank_absolute=7; title="Example 1" }
        @{ type="organic"; url="https://stackoverflow.com/q/123"; domain="stackoverflow.com"; rank_absolute=8; title="SO Question" }
        @{ type="organic"; url="https://www.reddit.com/r/test/2"; domain="www.reddit.com"; rank_absolute=9; title="Reddit Post 2" }
        @{ type="organic"; url="https://discourse.example.com/t/1"; domain="discourse.example.com"; rank_absolute=10; title="Discourse Thread" }
        @{ type="organic"; url="https://example2.com/page"; domain="example2.com"; rank_absolute=11; title="Example 2" }
        @{ type="organic"; url="https://example3.com/page"; domain="example3.com"; rank_absolute=12; title="Example 3" }
        @{ type="organic"; url="https://example4.com/page"; domain="example4.com"; rank_absolute=13; title="Example 4" }
    )
    $snapAOk = Seed-Snapshot -Query $spMainQuery -CapturedAt $_ctA -RawPayload @{items=$itemsA}
    if ($snapAOk) { Write-Host "  OK" -ForegroundColor Cyan } else { Write-Host "  FAIL" -ForegroundColor Red }
}

# ── Seed Fixture Snapshot B (older, main KT) ─────────────────────────────────
$snapBOk = $false
if ($spMainKtId) {
    Write-Host "Setup: Seeding Fixture B (main, older)" -NoNewline
    $itemsB = @(
        @{ type="featured_snippet"; url="https://different-owner.com/page"; domain="different-owner.com"; rank_absolute=1; title="Different Owner" }
        @{ type="organic"; url="https://www.reddit.com/r/other/1"; domain="www.reddit.com"; rank_absolute=2; title="Reddit Other" }
        @{ type="organic"; url="https://siteA.com/p1"; domain="siteA.com"; rank_absolute=3; title="Site A" }
        @{ type="organic"; url="https://siteB.com/p1"; domain="siteB.com"; rank_absolute=4; title="Site B" }
        @{ type="organic"; url="https://siteC.com/p1"; domain="siteC.com"; rank_absolute=5; title="Site C" }
        @{ type="organic"; url="https://siteD.com/p1"; domain="siteD.com"; rank_absolute=6; title="Site D" }
        @{ type="organic"; url="https://siteE.com/p1"; domain="siteE.com"; rank_absolute=7; title="Site E" }
    )
    $snapBOk = Seed-Snapshot -Query $spMainQuery -CapturedAt $_ctB -RawPayload @{items=$itemsB}
    if ($snapBOk) { Write-Host "  OK" -ForegroundColor Cyan } else { Write-Host "  FAIL" -ForegroundColor Red }
}

# ── Seed Fixture Snapshot C (oldest, main KT) ────────────────────────────────
$snapCOk = $false
if ($spMainKtId) {
    Write-Host "Setup: Seeding Fixture C (main, oldest)" -NoNewline
    $itemsC = @(
        @{ type="organic"; url="https://plain1.com/p"; domain="plain1.com"; rank_absolute=1; title="Plain 1" }
        @{ type="organic"; url="https://plain2.com/p"; domain="plain2.com"; rank_absolute=2; title="Plain 2" }
        @{ type="organic"; url="https://plain3.com/p"; domain="plain3.com"; rank_absolute=3; title="Plain 3" }
        @{ type="organic"; url="https://plain4.com/p"; domain="plain4.com"; rank_absolute=4; title="Plain 4" }
        @{ type="organic"; url="https://plain5.com/p"; domain="plain5.com"; rank_absolute=5; title="Plain 5" }
    )
    $snapCOk = Seed-Snapshot -Query $spMainQuery -CapturedAt $_ctC -RawPayload @{items=$itemsC}
    if ($snapCOk) { Write-Host "  OK" -ForegroundColor Cyan } else { Write-Host "  FAIL" -ForegroundColor Red }
}

# ── Seed Absent KT snapshot (all features absent) ────────────────────────────
$spAbsentOk = $false
if ($spAbsentKtId) {
    Write-Host "Setup: Seeding Absent fixture" -NoNewline
    $itemsAbsent = @(
        @{ type="organic"; url="https://onlyorganic1.com/p"; domain="onlyorganic1.com"; rank_absolute=1; title="Only Organic 1" }
        @{ type="organic"; url="https://onlyorganic2.com/p"; domain="onlyorganic2.com"; rank_absolute=2; title="Only Organic 2" }
    )
    $spAbsentOk = Seed-Snapshot -Query $spAbsentQuery -CapturedAt $_ctEdge -RawPayload @{items=$itemsAbsent}
    if ($spAbsentOk) { Write-Host "  OK" -ForegroundColor Cyan } else { Write-Host "  FAIL" -ForegroundColor Red }
}

# ── Seed FS-04 fixture (featured_snippet with no url/domain) ─────────────────
$spFs04Ok = $false
if ($spFs04KtId) {
    Write-Host "Setup: Seeding FS-04 fixture (unknown owner)" -NoNewline
    $itemsFs04 = @(
        @{ type="featured_snippet"; rank_absolute=1; title="Snippet No Owner" }
        @{ type="organic"; url="https://other.com/p"; domain="other.com"; rank_absolute=2 }
    )
    $spFs04Ok = Seed-Snapshot -Query $spFs04Query -CapturedAt $_ctEdge -RawPayload @{items=$itemsFs04}
    if ($spFs04Ok) { Write-Host "  OK" -ForegroundColor Cyan } else { Write-Host "  FAIL" -ForegroundColor Red }
}

# ── Seed FP-07 fixture (stackexchange subdomain) ─────────────────────────────
$spFp07Ok = $false
if ($spFp07KtId) {
    Write-Host "Setup: Seeding FP-07 fixture (stackexchange subdomain)" -NoNewline
    $itemsFp07 = @(
        @{ type="organic"; url="https://gaming.stackexchange.com/q/1"; domain="gaming.stackexchange.com"; rank_absolute=1; title="Gaming SE" }
        @{ type="organic"; url="https://notaforum.com/p"; domain="notaforum.com"; rank_absolute=2; title="Not A Forum" }
        @{ type="organic"; url="https://another.com/p"; domain="another.com"; rank_absolute=3; title="Another" }
    )
    $spFp07Ok = Seed-Snapshot -Query $spFp07Query -CapturedAt $_ctEdge -RawPayload @{items=$itemsFp07}
    if ($spFp07Ok) { Write-Host "  OK" -ForegroundColor Cyan } else { Write-Host "  FAIL" -ForegroundColor Red }
}

# ── Seed EC-01 fixture (empty items array) ────────────────────────────────────
$spEc01Ok = $false
if ($spEc01KtId) {
    Write-Host "Setup: Seeding EC-01 fixture (empty items)" -NoNewline
    $spEc01Ok = Seed-Snapshot -Query $spEc01Query -CapturedAt $_ctEdge -RawPayload @{items=@()}
    if ($spEc01Ok) { Write-Host "  OK" -ForegroundColor Cyan } else { Write-Host "  FAIL" -ForegroundColor Red }
}

# ── Seed EC-02 fixture (missing items field) ──────────────────────────────────
$spEc02Ok = $false
if ($spEc02KtId) {
    Write-Host "Setup: Seeding EC-02 fixture (missing items)" -NoNewline
    $spEc02Ok = Seed-Snapshot -Query $spEc02Query -CapturedAt $_ctEdge -RawPayload @{noitems="true"}
    if ($spEc02Ok) { Write-Host "  OK" -ForegroundColor Cyan } else { Write-Host "  FAIL" -ForegroundColor Red }
}

# ── Seed EC-05 fixture (no organic results) ───────────────────────────────────
$spEc05Ok = $false
if ($spEc05KtId) {
    Write-Host "Setup: Seeding EC-05 fixture (no organic items)" -NoNewline
    $itemsEc05 = @(
        @{ type="featured_snippet"; url="https://fs.com/p"; domain="fs.com"; rank_absolute=1 }
        @{ type="local_pack"; rank_absolute=2 }
    )
    $spEc05Ok = Seed-Snapshot -Query $spEc05Query -CapturedAt $_ctEdge -RawPayload @{items=$itemsEc05}
    if ($spEc05Ok) { Write-Host "  OK" -ForegroundColor Cyan } else { Write-Host "  FAIL" -ForegroundColor Red }
}

# ── EC-03: no snapshots seeded for spEc03KtId (intentional) ──────────────────

$spMainSeedOk = $snapAOk -and $snapBOk -and $snapCOk

# ==============================================================================
# Category 1: Featured Snippet (SP-FS-*)
# ==============================================================================

# SP-FS-01: Present with owner
try {
    Write-Host "Testing: SP-FS-01 featured snippet present with owner" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $ok = ($d.featuredSnippet.latestStatus -eq "present") -and
                  ($d.featuredSnippet.latestOwner.domain -eq "example-fs.com") -and
                  ($d.featuredSnippet.latestOwner.url -eq "https://example-fs.com/guide")
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (status=" + $d.featuredSnippet.latestStatus + " domain=" + $d.featuredSnippet.latestOwner.domain + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-FS-02: History shows transitions
try {
    Write-Host "Testing: SP-FS-02 featured snippet history transitions" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions?snapshotLimit=3"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $hist = $d.featuredSnippet.history
            $ok = ($hist.Count -eq 3) -and
                  ($hist[0].status -eq "present") -and ($hist[0].owner.domain -eq "example-fs.com") -and
                  ($hist[1].status -eq "present") -and ($hist[1].owner.domain -eq "different-owner.com") -and
                  ($hist[2].status -eq "absent")
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (histCount=" + $hist.Count + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-FS-03: Absent snapshot
try {
    Write-Host "Testing: SP-FS-03 featured snippet absent" -NoNewline
    if (-not $spAbsentOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spAbsentKtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $ok = ($d.featuredSnippet.latestStatus -eq "absent") -and ($null -eq $d.featuredSnippet.latestOwner)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (status=" + $d.featuredSnippet.latestStatus + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-FS-04: Unknown owner
try {
    Write-Host "Testing: SP-FS-04 featured snippet unknown owner" -NoNewline
    if (-not $spFs04Ok) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spFs04KtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $ok = ($d.featuredSnippet.latestStatus -eq "present_unknown_owner")
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (status=" + $d.featuredSnippet.latestStatus + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 2: Video Carousel (SP-VC-*)
# ==============================================================================

# SP-VC-01: Present with occupants
try {
    Write-Host "Testing: SP-VC-01 video carousel present with occupants" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $ok = ($d.videoCarousel.latestStatus -eq "present") -and ($d.videoCarousel.latestOccupantCount -eq 2)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (status=" + $d.videoCarousel.latestStatus + " count=" + $d.videoCarousel.latestOccupantCount + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-VC-02: Occupant ordering (rank_absolute ASC)
try {
    Write-Host "Testing: SP-VC-02 video carousel occupant ordering" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $occ = $d.videoCarousel.latestOccupants
            $ok = ($occ.Count -eq 2) -and ($occ[0].rank -eq 4) -and ($occ[1].rank -eq 5)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (ranks=" + $occ[0].rank + "," + $occ[1].rank + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-VC-03: Absent
try {
    Write-Host "Testing: SP-VC-03 video carousel absent" -NoNewline
    if (-not $spAbsentOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spAbsentKtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $ok = ($d.videoCarousel.latestStatus -eq "absent") -and ($d.videoCarousel.latestOccupantCount -eq 0)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (status=" + $d.videoCarousel.latestStatus + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-VC-04: Domain extraction
try {
    Write-Host "Testing: SP-VC-04 video carousel domain extraction" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $occ = $d.videoCarousel.latestOccupants
            $ok = ($occ[0].domain -eq "www.youtube.com") -and ($occ[1].domain -eq "www.youtube.com")
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (domains=" + $occ[0].domain + "," + $occ[1].domain + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 3: Forum Presence (SP-FP-*)
# ==============================================================================

# SP-FP-01: Reddit + SO detected
try {
    Write-Host "Testing: SP-FP-01 reddit and stackoverflow detected" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $domains = $d.forumPresence.latestDomainBreakdown | ForEach-Object { $_.domain }
            $ok = ($d.forumPresence.latestForumCount -eq 3) -and
                  ($domains -contains "www.reddit.com") -and ($domains -contains "stackoverflow.com")
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (count=" + $d.forumPresence.latestForumCount + " domains=" + ($domains -join ",") + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-FP-02: Forum share computed
try {
    Write-Host "Testing: SP-FP-02 forum share 0.375" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $ok = ($d.forumPresence.latestForumShare -eq 0.375) -and ($d.forumPresence.latestTotalOrganicCount -eq 8)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (share=" + $d.forumPresence.latestForumShare + " organic=" + $d.forumPresence.latestTotalOrganicCount + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-FP-03: Domain breakdown ordered (reddit count=2 first, SO count=1 second)
try {
    Write-Host "Testing: SP-FP-03 forum domain breakdown ordering" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $bd = $d.forumPresence.latestDomainBreakdown
            $ok = ($bd.Count -eq 2) -and
                  ($bd[0].domain -eq "www.reddit.com") -and ($bd[0].count -eq 2) -and
                  ($bd[1].domain -eq "stackoverflow.com") -and ($bd[1].count -eq 1)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (bd=" + ($bd | ConvertTo-Json -Compress) + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-FP-04: No forums
try {
    Write-Host "Testing: SP-FP-04 forum presence absent" -NoNewline
    if (-not $spAbsentOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spAbsentKtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $ok = ($d.forumPresence.latestStatus -eq "absent") -and ($d.forumPresence.latestForumCount -eq 0)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (status=" + $d.forumPresence.latestStatus + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-FP-05: History tracks share
try {
    Write-Host "Testing: SP-FP-05 forum presence history tracks share" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions?snapshotLimit=3"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $hist = $d.forumPresence.history
            # DESC order: A (0.375) -> B (1/6 ≈ 0.167) -> C (0)
            $ok = ($hist.Count -eq 3) -and
                  ($hist[0].forumShare -eq 0.375) -and
                  ($hist[1].forumShare -gt 0) -and ($hist[1].forumShare -lt 0.375) -and
                  ($hist[2].forumShare -eq 0)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (shares=" + $hist[0].forumShare + "," + $hist[1].forumShare + "," + $hist[2].forumShare + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-FP-06: Non-allowlist domain excluded
try {
    Write-Host "Testing: SP-FP-06 discourse.example.com not counted as forum" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $forumDomains = $d.forumPresence.latestDomainBreakdown | ForEach-Object { $_.domain }
            $ok = ($forumDomains -notcontains "discourse.example.com") -and ($d.forumPresence.latestForumCount -eq 3)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (domains=" + ($forumDomains -join ",") + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-FP-07: Stackexchange subdomain matched
try {
    Write-Host "Testing: SP-FP-07 gaming.stackexchange.com counted as forum" -NoNewline
    if (-not $spFp07Ok) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spFp07KtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $forumDomains = $d.forumPresence.latestDomainBreakdown | ForEach-Object { $_.domain }
            $ok = ($d.forumPresence.latestForumCount -eq 1) -and ($forumDomains -contains "gaming.stackexchange.com")
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (count=" + $d.forumPresence.latestForumCount + " domains=" + ($forumDomains -join ",") + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 4: Local Pack (SP-LP-*)
# ==============================================================================

# SP-LP-01: Present with rank
try {
    Write-Host "Testing: SP-LP-01 local pack present with rank" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $ok = ($d.localPack.latestStatus -eq "present") -and ($d.localPack.latestRank -eq 3)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (status=" + $d.localPack.latestStatus + " rank=" + $d.localPack.latestRank + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-LP-02: Absent
try {
    Write-Host "Testing: SP-LP-02 local pack absent" -NoNewline
    if (-not $spAbsentOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spAbsentKtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $ok = ($d.localPack.latestStatus -eq "absent") -and ($null -eq $d.localPack.latestRank)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (status=" + $d.localPack.latestStatus + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-LP-03: History tracks presence
try {
    Write-Host "Testing: SP-LP-03 local pack history present/absent/absent" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions?snapshotLimit=3"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $hist = $d.localPack.history
            $ok = ($hist.Count -eq 3) -and
                  ($hist[0].status -eq "present") -and ($hist[0].rank -eq 3) -and
                  ($hist[1].status -eq "absent") -and
                  ($hist[2].status -eq "absent")
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (histCount=" + $hist.Count + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 5: Project Isolation (SP-ISO-*)
# ==============================================================================

# SP-ISO-01: Cross-project non-disclosure
try {
    Write-Host "Testing: SP-ISO-01 cross-project non-disclosure 404" -NoNewline
    if (-not $spMainKtId) { Write-Host "  SKIP (KT not available)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    elseif ($OtherHeaders.Count -eq 0) { Write-Host "  SKIP (OtherHeaders not configured)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions" -UseHeaders $OtherHeaders
        if ($r.StatusCode -eq 404) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (got " + $r.StatusCode + ", expected 404)") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-ISO-02: Nonexistent target
try {
    Write-Host "Testing: SP-ISO-02 nonexistent target 404" -NoNewline
    $fakeId = "00000000-0000-4000-a000-ffffffffffff"
    $r = Invoke-SpGet -Url "$Base$spRoute/$fakeId/serp-promotions"
    if ($r.StatusCode -eq 404) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (got " + $r.StatusCode + ", expected 404)") -ForegroundColor Red; Hammer-Record FAIL }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 6: Query Parameter Validation (SP-QP-*)
# ==============================================================================

# SP-QP-01: Invalid UUID
try {
    Write-Host "Testing: SP-QP-01 invalid UUID 400" -NoNewline
    $r = Invoke-SpGet -Url "$Base$spRoute/not-a-uuid/serp-promotions"
    if ($r.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (got " + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-QP-02: snapshotLimit=0
try {
    Write-Host "Testing: SP-QP-02 snapshotLimit=0 rejected" -NoNewline
    if (-not $spMainKtId) { Write-Host "  SKIP (KT not available)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions?snapshotLimit=0"
        if ($r.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (got " + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-QP-03: snapshotLimit=21
try {
    Write-Host "Testing: SP-QP-03 snapshotLimit=21 rejected" -NoNewline
    if (-not $spMainKtId) { Write-Host "  SKIP (KT not available)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions?snapshotLimit=21"
        if ($r.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (got " + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-QP-04: snapshotLimit=abc
try {
    Write-Host "Testing: SP-QP-04 snapshotLimit=abc rejected" -NoNewline
    if (-not $spMainKtId) { Write-Host "  SKIP (KT not available)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions?snapshotLimit=abc"
        if ($r.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (got " + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-QP-05: windowDays=0
try {
    Write-Host "Testing: SP-QP-05 windowDays=0 rejected" -NoNewline
    if (-not $spMainKtId) { Write-Host "  SKIP (KT not available)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions?windowDays=0"
        if ($r.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (got " + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-QP-06: windowDays=366
try {
    Write-Host "Testing: SP-QP-06 windowDays=366 rejected" -NoNewline
    if (-not $spMainKtId) { Write-Host "  SKIP (KT not available)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions?windowDays=366"
        if ($r.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (got " + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-QP-07: Valid snapshotLimit=5
try {
    Write-Host "Testing: SP-QP-07 valid snapshotLimit=5 accepted" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions?snapshotLimit=5"
        if ($r.StatusCode -eq 200) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (got " + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 7: Deterministic Ordering (SP-DO-*)
# ==============================================================================

# SP-DO-01: Repeated request identical
try {
    Write-Host "Testing: SP-DO-01 repeated request identical response" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r1 = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions"
        $r2 = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions"
        if (($r1.StatusCode -eq 200) -and ($r2.StatusCode -eq 200) -and ($r1.Content -eq $r2.Content)) {
            Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
        } else {
            Write-Host "  FAIL (responses differ or non-200)" -ForegroundColor Red; Hammer-Record FAIL
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-DO-02: History ordering stable
try {
    Write-Host "Testing: SP-DO-02 history ordering stable across calls" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r1 = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions?snapshotLimit=3"
        $r2 = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions?snapshotLimit=3"
        if (($r1.StatusCode -eq 200) -and ($r2.StatusCode -eq 200)) {
            $d1 = ($r1.Content | ConvertFrom-Json).data
            $d2 = ($r2.Content | ConvertFrom-Json).data
            $fsH1 = ($d1.featuredSnippet.history | ForEach-Object { $_.snapshotId }) -join ","
            $fsH2 = ($d2.featuredSnippet.history | ForEach-Object { $_.snapshotId }) -join ","
            $ok = ($fsH1 -eq $fsH2) -and ($fsH1.Length -gt 0)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host "  FAIL (history ordering differs)" -ForegroundColor Red; Hammer-Record FAIL }
        } else {
            Write-Host "  FAIL (non-200)" -ForegroundColor Red; Hammer-Record FAIL
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 8: Read-Only Verification (SP-RO-*)
# ==============================================================================

# SP-RO-01: No state mutation
try {
    Write-Host "Testing: SP-RO-01 read-only no state mutation" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        # Count snapshots before
        $h = @{ "Content-Type" = "application/json" }
        foreach ($k in $Headers.Keys) { $h[$k] = $Headers[$k] }
        $beforeResp = Invoke-WebRequest -Uri "$Base/api/seo/serp-snapshots?query=$spMainQuery&limit=1" -Method GET -Headers $h -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
        $beforeTotal = ($beforeResp.Content | ConvertFrom-Json).pagination.total

        # Hit the promotions route
        $null = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions"

        # Count snapshots after
        $afterResp = Invoke-WebRequest -Uri "$Base/api/seo/serp-snapshots?query=$spMainQuery&limit=1" -Method GET -Headers $h -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
        $afterTotal = ($afterResp.Content | ConvertFrom-Json).pagination.total

        if ($beforeTotal -eq $afterTotal) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (before=" + $beforeTotal + " after=" + $afterTotal + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 9: Edge Cases (SP-EC-*)
# ==============================================================================

# SP-EC-01: Empty items array
try {
    Write-Host "Testing: SP-EC-01 empty items array all absent" -NoNewline
    if (-not $spEc01Ok) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spEc01KtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $ok = ($d.featuredSnippet.latestStatus -eq "absent") -and
                  ($d.videoCarousel.latestStatus -eq "absent") -and
                  ($d.forumPresence.latestStatus -eq "absent") -and
                  ($d.localPack.latestStatus -eq "absent") -and
                  ($d.parseWarning -eq $false)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (parseWarning=" + $d.parseWarning + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-EC-02: Missing items field
try {
    Write-Host "Testing: SP-EC-02 missing items field parseWarning true" -NoNewline
    if (-not $spEc02Ok) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spEc02KtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $ok = ($d.featuredSnippet.latestStatus -eq "absent") -and
                  ($d.videoCarousel.latestStatus -eq "absent") -and
                  ($d.forumPresence.latestStatus -eq "absent") -and
                  ($d.localPack.latestStatus -eq "absent") -and
                  ($d.parseWarning -eq $true)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (parseWarning=" + $d.parseWarning + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-EC-03: No snapshots exist
try {
    Write-Host "Testing: SP-EC-03 no snapshots all empty" -NoNewline
    if (-not $spEc03KtId) { Write-Host "  SKIP (KT not available)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spEc03KtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $ok = ($d.snapshotCount -eq 0) -and
                  ($d.featuredSnippet.latestStatus -eq "absent") -and
                  ($d.videoCarousel.latestStatus -eq "absent") -and
                  ($d.forumPresence.latestStatus -eq "absent") -and
                  ($d.localPack.latestStatus -eq "absent")
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (snapshotCount=" + $d.snapshotCount + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-EC-04: snapshotLimit=1 default (history has exactly 1 entry)
try {
    Write-Host "Testing: SP-EC-04 default snapshotLimit=1 history length 1" -NoNewline
    if (-not $spMainSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spMainKtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $ok = ($d.featuredSnippet.history.Count -eq 1) -and
                  ($d.forumPresence.history.Count -eq 1) -and
                  ($d.localPack.history.Count -eq 1) -and
                  ($d.snapshotCount -eq 1)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (fsHist=" + $d.featuredSnippet.history.Count + " snapshotCount=" + $d.snapshotCount + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# SP-EC-05: Forum share zero denominator (no organic results)
try {
    Write-Host "Testing: SP-EC-05 no organic results forumShare null" -NoNewline
    if (-not $spEc05Ok) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r = Invoke-SpGet -Url "$Base$spRoute/$spEc05KtId/serp-promotions"
        if ($r.StatusCode -ne 200) { Write-Host ("  FAIL (status=" + $r.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
        else {
            $d = ($r.Content | ConvertFrom-Json).data
            $ok = ($null -eq $d.forumPresence.latestForumShare) -and
                  ($d.forumPresence.latestTotalOrganicCount -eq 0) -and
                  ($d.forumPresence.latestForumCount -eq 0)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (share=" + $d.forumPresence.latestForumShare + " organic=" + $d.forumPresence.latestTotalOrganicCount + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }
