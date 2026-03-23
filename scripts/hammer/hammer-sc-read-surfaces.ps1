# hammer-sc-read-surfaces.ps1 — Search Console performance read surfaces hammer tests
# Standalone-safe and coordinator-safe.

param(
    [string]$Base = "http://localhost:3000",
    [string]$ProjectId,
    [string]$ProjectSlug,
    [string]$OtherProjectId,
    [string]$OtherProjectSlug
)

$script:StandaloneMode = -not [bool](Get-Command Hammer-Section -ErrorAction SilentlyContinue)
if ($script:StandaloneMode) {
    $ErrorActionPreference = "Continue"
    $Base = $Base.TrimEnd('/')
    $script:PassCount = 0
    $script:FailCount = 0
    $script:SkipCount = 0

    . "$PSScriptRoot\hammer-lib.ps1"

    $Headers = Get-ProjectHeaders -ProjectIdValue $ProjectId -ProjectSlugValue $ProjectSlug
    $OtherHeaders = Get-ProjectHeaders -ProjectIdValue $OtherProjectId -ProjectSlugValue $OtherProjectSlug

    if ($Headers.Count -eq 0) {
        Write-Host "No project context supplied — auto-bootstrapping hammer project..." -ForegroundColor Cyan
        $_autoSlug = "hammer-auto-scrs-$(Get-Date -Format 'yyyyMMddHHmmss')"
        try {
            $_autoBody = @{ name = "Hammer Auto Project"; slug = $_autoSlug; description = "Auto-created by hammer-sc-read-surfaces" } | ConvertTo-Json
            $_autoResp = Invoke-WebRequest -Uri "$Base/api/projects" -Method POST -Headers @{ "Content-Type" = "application/json" } -Body $_autoBody -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
            if ($_autoResp.StatusCode -eq 201) {
                $_autoProject = ($_autoResp.Content | ConvertFrom-Json).data
                $ProjectId = $_autoProject.id
                $Headers = Get-ProjectHeaders -ProjectIdValue $ProjectId
                Write-Host ("  Auto-bootstrapped project: id=" + $ProjectId + " slug=" + $_autoSlug) -ForegroundColor Cyan
            } else {
                Write-Host ("  FATAL: auto-bootstrap failed (status=" + $_autoResp.StatusCode + ")") -ForegroundColor Red
                exit 1
            }
        } catch {
            Write-Host ("  FATAL: auto-bootstrap exception: " + $_.Exception.Message) -ForegroundColor Red
            exit 1
        }
    }

    if ($OtherHeaders.Count -eq 0) {
        Write-Host "No other-project context supplied — auto-bootstrapping second project..." -ForegroundColor Cyan
        $_otherSlug = "hammer-other-scrs-$(Get-Date -Format 'yyyyMMddHHmmss')"
        try {
            $_otherBody = @{ name = "Hammer Other Project"; slug = $_otherSlug; description = "Cross-project isolation target for hammer-sc-read-surfaces" } | ConvertTo-Json
            $_otherResp = Invoke-WebRequest -Uri "$Base/api/projects" -Method POST -Headers @{ "Content-Type" = "application/json" } -Body $_otherBody -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
            if ($_otherResp.StatusCode -eq 201) {
                $_otherProject = ($_otherResp.Content | ConvertFrom-Json).data
                $OtherProjectId = $_otherProject.id
                $OtherHeaders = Get-ProjectHeaders -ProjectIdValue $OtherProjectId
                Write-Host ("  Auto-bootstrapped other project: id=" + $OtherProjectId + " slug=" + $_otherSlug) -ForegroundColor Cyan
            } else {
                Write-Host ("  WARNING: other-project auto-bootstrap failed (status=" + $_otherResp.StatusCode + "); cross-project tests will SKIP") -ForegroundColor DarkYellow
            }
        } catch {
            Write-Host ("  WARNING: other-project auto-bootstrap exception: " + $_.Exception.Message + "; cross-project tests will SKIP") -ForegroundColor DarkYellow
        }
    }
}

Hammer-Section "SC PERFORMANCE READ SURFACES TESTS"

$scrsRunId = (Get-Date).Ticks
$scrsIngestUrl = "$Base/api/owned-performance/search-console/ingest"
$scrsSiteUrl = "https://www.scrs-test-$scrsRunId.com/"
$scrsPropertyType = "url_prefix"
$scrsTargetId = $null
$scrsEmptyTargetId = $null
$scrsSeedSkipped = $false

$_scrsDate1 = (Get-Date).AddDays(-3).ToString("yyyy-MM-dd")
$_scrsDate2 = (Get-Date).AddDays(-2).ToString("yyyy-MM-dd")

function Invoke-ScRead {
    param([string]$Url, [hashtable]$UseHeaders = $Headers)
    $h = @{ "Content-Type" = "application/json" }
    foreach ($k in $UseHeaders.Keys) { $h[$k] = $UseHeaders[$k] }
    return Invoke-WebRequest -Uri $Url -Method GET -Headers $h -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
}

function Invoke-ScIngest {
    param([object]$Body, [hashtable]$UseHeaders = $Headers)
    $json = $Body | ConvertTo-Json -Depth 20 -Compress
    $h = @{ "Content-Type" = "application/json" }
    foreach ($k in $UseHeaders.Keys) { $h[$k] = $UseHeaders[$k] }
    return Invoke-WebRequest -Uri $scrsIngestUrl -Method POST -Headers $h -Body $json -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
}

$scrsSetA = @{
    captureRef = "hammer-scrs-a-$scrsRunId"
    target = @{ siteUrl = $scrsSiteUrl; propertyType = $scrsPropertyType }
    rows = @(
        @{ page = "${scrsSiteUrl}page-a"; reportingDate = $_scrsDate1; clicks = 10; impressions = 100; ctr = 0.1; position = 3.0; rawPayload = @{ s = 'a1' } }
        @{ page = "${scrsSiteUrl}page-b"; reportingDate = $_scrsDate1; clicks = 5; impressions = 50; ctr = 0.1; position = 8.0; rawPayload = @{ s = 'a2' } }
        @{ page = "${scrsSiteUrl}page-c"; reportingDate = $_scrsDate1; clicks = 0; impressions = 0; ctr = 0.0; position = 0.0; rawPayload = @{ s = 'a3' } }
        @{ page = "${scrsSiteUrl}page-a"; reportingDate = $_scrsDate2; clicks = 15; impressions = 120; ctr = 0.125; position = 2.5; rawPayload = @{ s = 'a4' } }
        @{ page = "${scrsSiteUrl}page-b"; reportingDate = $_scrsDate2; clicks = 8; impressions = 80; ctr = 0.1; position = 7.0; rawPayload = @{ s = 'a5' } }
        @{ page = "${scrsSiteUrl}page-d"; reportingDate = $_scrsDate2; clicks = 2; impressions = 20; ctr = 0.1; position = 12.0; rawPayload = @{ s = 'a6' } }
    )
}

Write-Host "Seeding SC read-surfaces fixture Set A..." -NoNewline
try {
    $_respA = Invoke-ScIngest -Body $scrsSetA
    if ($_respA.StatusCode -eq 201) {
        $_dataA = ($_respA.Content | ConvertFrom-Json).data
        $scrsTargetId = $_dataA.targetId
        Write-Host "  PASS (targetId=$scrsTargetId)" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (status=" + $_respA.StatusCode + " body=" + $_respA.Content + ")") -ForegroundColor Red; Hammer-Record FAIL
        $scrsSeedSkipped = $true
    }
} catch {
    Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL
    $scrsSeedSkipped = $true
}

if (-not $scrsSeedSkipped) {
    Start-Sleep -Milliseconds 100
    $scrsSetB = @{
        captureRef = "hammer-scrs-b-$scrsRunId"
        target = @{ siteUrl = $scrsSiteUrl; propertyType = $scrsPropertyType }
        rows = @(
            @{ page = "${scrsSiteUrl}page-a"; reportingDate = $_scrsDate1; clicks = 12; impressions = 110; ctr = 0.1091; position = 2.0; rawPayload = @{ s = 'b1' } }
            @{ page = "${scrsSiteUrl}page-b"; reportingDate = $_scrsDate2; clicks = 9; impressions = 90; ctr = 0.1; position = 6.0; rawPayload = @{ s = 'b2' } }
        )
    }
    Write-Host "Seeding SC read-surfaces fixture Set B (replay)..." -NoNewline
    try {
        $_respB = Invoke-ScIngest -Body $scrsSetB
        if ($_respB.StatusCode -eq 201) {
            Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
        } else {
            Write-Host ("  FAIL (status=" + $_respB.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL
            $scrsSeedSkipped = $true
        }
    } catch {
        Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL
        $scrsSeedSkipped = $true
    }
}

if (-not $scrsSeedSkipped) {
    $scrsEmptySiteUrl = "https://www.scrs-empty-$scrsRunId.com/"
    $scrsSetC = @{
        captureRef = "hammer-scrs-c-$scrsRunId"
        target = @{ siteUrl = $scrsEmptySiteUrl; propertyType = 'url_prefix' }
        rows = @(
            @{ page = "${scrsEmptySiteUrl}old-page"; reportingDate = '2020-01-01'; clicks = 1; impressions = 10; ctr = 0.1; position = 4.0; rawPayload = @{ s = 'c1' } }
        )
    }
    Write-Host "Seeding SC read-surfaces fixture Set C (minimal target)..." -NoNewline
    try {
        $_respC = Invoke-ScIngest -Body $scrsSetC
        if ($_respC.StatusCode -eq 201) {
            $_dataC = ($_respC.Content | ConvertFrom-Json).data
            $scrsEmptyTargetId = $_dataC.targetId
            Write-Host "  PASS (emptyTargetId=$scrsEmptyTargetId)" -ForegroundColor Green; Hammer-Record PASS
        } else {
            Write-Host ("  FAIL (status=" + $_respC.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL
        }
    } catch {
        Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL
    }
}

$scrsOverviewUrl = "$Base/api/owned-performance/search-console/targets/$scrsTargetId/performance-overview"
$scrsHistoryUrl = "$Base/api/owned-performance/search-console/targets/$scrsTargetId/page-performance-history"

if ($scrsSeedSkipped) {
    Write-Host "SKIP PO-01..PO-09 (seed failed)" -ForegroundColor DarkYellow; 1..9 | ForEach-Object { Hammer-Record SKIP }
} else {
    Write-Host "Testing: PO-01 overview shape" -NoNewline
    $_po = Invoke-ScRead -Url "$scrsOverviewUrl`?windowDays=90"
    if ($_po.StatusCode -eq 200) {
        $_pod = ($_po.Content | ConvertFrom-Json).data
        if ($_pod.target -and $_pod.summary -and $_pod.topPages -and $_pod.meta) {
            Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
        } else { Write-Host "  FAIL (missing sections)" -ForegroundColor Red; Hammer-Record FAIL }
    } else { Write-Host ("  FAIL (status=" + $_po.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PO-02 overview totals" -NoNewline
    if ($_pod.summary.totalClicks -eq 43 -and $_pod.summary.totalImpressions -eq 390 -and $_pod.summary.uniquePageDayCount -eq 6) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (clicks=" + $_pod.summary.totalClicks + " impressions=" + $_pod.summary.totalImpressions + " count=" + $_pod.summary.uniquePageDayCount + ")") -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PO-03 overview weighted ctr" -NoNewline
    if ($_pod.summary.weightedCtr -ge 0.1102 -and $_pod.summary.weightedCtr -le 0.1104) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (ctr=" + $_pod.summary.weightedCtr + ")") -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PO-04 overview weighted position" -NoNewline
    if ($_pod.summary.impressionWeightedAveragePosition -ge 4.3589 -and $_pod.summary.impressionWeightedAveragePosition -le 4.3591) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (position=" + $_pod.summary.impressionWeightedAveragePosition + ")") -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PO-05 top pages ordering" -NoNewline
    if ($_pod.topPages.Count -ge 4 -and $_pod.topPages[0].page -eq "${scrsSiteUrl}page-a" -and $_pod.topPages[1].page -eq "${scrsSiteUrl}page-b") { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host "  FAIL (unexpected ordering)" -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PO-06 top page-a aggregate" -NoNewline
    $_pA = $_pod.topPages | Where-Object { $_.page -eq "${scrsSiteUrl}page-a" }
    if ($_pA.clicks -eq 27 -and $_pA.impressions -eq 230 -and $_pA.dayCount -eq 2) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (clicks=" + $_pA.clicks + " impressions=" + $_pA.impressions + " dayCount=" + $_pA.dayCount + ")") -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PO-07 pageLimit respected" -NoNewline
    $_po2 = Invoke-ScRead -Url "$scrsOverviewUrl`?windowDays=90&pageLimit=2"
    $_po2d = ($_po2.Content | ConvertFrom-Json).data
    if ($_po2d.topPages.Count -eq 2) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (count=" + $_po2d.topPages.Count + ")") -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PO-08 earliest/latest dates" -NoNewline
    if ($_pod.summary.earliestReportingDate -eq $_scrsDate1 -and $_pod.summary.latestReportingDate -eq $_scrsDate2) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (earliest=" + $_pod.summary.earliestReportingDate + " latest=" + $_pod.summary.latestReportingDate + ")") -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PO-09 source honesty meta" -NoNewline
    if ($_pod.meta.surface -eq 'sc-performance-overview' -and $_pod.meta.scope -eq 'page_day_final_only' -and $_pod.meta.dedupApplied -eq $true) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host "  FAIL" -ForegroundColor Red; Hammer-Record FAIL }
}

if ($scrsSeedSkipped) {
    Write-Host "SKIP PH-01..PH-08 (seed failed)" -ForegroundColor DarkYellow; 1..8 | ForEach-Object { Hammer-Record SKIP }
} else {
    $_pageA = [System.Uri]::EscapeDataString("${scrsSiteUrl}page-a")
    $_phUrl = "$scrsHistoryUrl`?page=$_pageA&windowDays=90"

    Write-Host "Testing: PH-01 history shape" -NoNewline
    $_ph = Invoke-ScRead -Url $_phUrl
    if ($_ph.StatusCode -eq 200) {
        $_phd = ($_ph.Content | ConvertFrom-Json).data
        if ($_phd.target -and $_phd.summary -and $_phd.series -and $_phd.meta -and $_phd.page) {
            Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
        } else { Write-Host "  FAIL (missing fields)" -ForegroundColor Red; Hammer-Record FAIL }
    } else { Write-Host ("  FAIL (status=" + $_ph.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PH-02 chronological ordering" -NoNewline
    if ($_phd.series.Count -eq 2 -and $_phd.series[0].reportingDate -eq $_scrsDate1 -and $_phd.series[1].reportingDate -eq $_scrsDate2) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host "  FAIL" -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PH-03 replay dedup applied" -NoNewline
    if ($_phd.series[0].clicks -eq 12 -and $_phd.series[0].impressions -eq 110 -and $_phd.series[0].position -eq 2) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (clicks=" + $_phd.series[0].clicks + " impressions=" + $_phd.series[0].impressions + " position=" + $_phd.series[0].position + ")") -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PH-04 history totals" -NoNewline
    if ($_phd.summary.totalClicks -eq 27 -and $_phd.summary.totalImpressions -eq 230 -and $_phd.summary.dayCount -eq 2) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host "  FAIL" -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PH-05 history weighted ctr" -NoNewline
    if ($_phd.summary.weightedCtr -ge 0.1173 -and $_phd.summary.weightedCtr -le 0.1175) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (ctr=" + $_phd.summary.weightedCtr + ")") -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PH-06 empty page returns 200" -NoNewline
    $_pageNone = [System.Uri]::EscapeDataString("${scrsSiteUrl}does-not-exist")
    $_phEmpty = Invoke-ScRead -Url "$scrsHistoryUrl`?page=$_pageNone&windowDays=90"
    $_phEmptyD = ($_phEmpty.Content | ConvertFrom-Json).data
    if ($_phEmpty.StatusCode -eq 200 -and $_phEmptyD.series.Count -eq 0 -and $_phEmptyD.summary.dayCount -eq 0) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host "  FAIL" -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PH-07 page meta honesty" -NoNewline
    if ($_phd.meta.surface -eq 'sc-page-performance-history' -and $_phd.meta.scope -eq 'page_day_final_only' -and $_phd.meta.dedupApplied -eq $true) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host "  FAIL" -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: PH-08 full URL echoed" -NoNewline
    if ($_phd.page -eq "${scrsSiteUrl}page-a") { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host "  FAIL" -ForegroundColor Red; Hammer-Record FAIL }
}

if ($scrsSeedSkipped -or $OtherHeaders.Count -eq 0) {
    $_isoReason = if ($scrsSeedSkipped) { 'seed failed' } else { 'no other-project' }
    Write-Host "SKIP ISO-01..ISO-02 ($_isoReason)" -ForegroundColor DarkYellow; 1..2 | ForEach-Object { Hammer-Record SKIP }
} else {
    Write-Host "Testing: ISO-01 cross-project overview" -NoNewline
    $_iso1 = Invoke-ScRead -Url "$scrsOverviewUrl`?windowDays=90" -UseHeaders $OtherHeaders
    if ($_iso1.StatusCode -eq 404) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $_iso1.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: ISO-02 cross-project history" -NoNewline
    $_pageA2 = [System.Uri]::EscapeDataString("${scrsSiteUrl}page-a")
    $_iso2 = Invoke-ScRead -Url "$scrsHistoryUrl`?page=$_pageA2&windowDays=90" -UseHeaders $OtherHeaders
    if ($_iso2.StatusCode -eq 404) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $_iso2.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
}

Write-Host "Testing: MI-01 invalid UUID overview" -NoNewline
$_mi01 = Invoke-ScRead -Url "$Base/api/owned-performance/search-console/targets/not-a-uuid/performance-overview"
if ($_mi01.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
else { Write-Host ("  FAIL (status=" + $_mi01.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }

Write-Host "Testing: MI-02 nonexistent target overview" -NoNewline
$_mi02 = Invoke-ScRead -Url "$Base/api/owned-performance/search-console/targets/00000000-0000-4000-a000-000000000099/performance-overview"
if ($_mi02.StatusCode -eq 404) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
else { Write-Host ("  FAIL (status=" + $_mi02.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }

if (-not $scrsSeedSkipped) {
    Write-Host "Testing: MI-03 missing page" -NoNewline
    $_mi03 = Invoke-ScRead -Url "$scrsHistoryUrl`?windowDays=90"
    if ($_mi03.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $_mi03.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: MI-04 empty page" -NoNewline
    $_mi04 = Invoke-ScRead -Url "$scrsHistoryUrl`?page=&windowDays=90"
    if ($_mi04.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $_mi04.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: MI-05 invalid windowDays" -NoNewline
    $_mi05 = Invoke-ScRead -Url "$scrsOverviewUrl`?windowDays=0"
    if ($_mi05.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $_mi05.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: MI-06 invalid pageLimit" -NoNewline
    $_mi06 = Invoke-ScRead -Url "$scrsOverviewUrl`?pageLimit=51"
    if ($_mi06.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $_mi06.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
}

if ($scrsSeedSkipped) {
    Write-Host "SKIP DO-01..DO-02 (seed failed)" -ForegroundColor DarkYellow; 1..2 | ForEach-Object { Hammer-Record SKIP }
} else {
    Write-Host "Testing: DO-01 repeated overview identical" -NoNewline
    $_do1a = (Invoke-ScRead -Url "$scrsOverviewUrl`?windowDays=90").Content
    $_do1b = (Invoke-ScRead -Url "$scrsOverviewUrl`?windowDays=90").Content
    if ($_do1a -eq $_do1b) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host "  FAIL (responses differ)" -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: DO-02 repeated history identical" -NoNewline
    $_pageA4 = [System.Uri]::EscapeDataString("${scrsSiteUrl}page-a")
    $_do2a = (Invoke-ScRead -Url "$scrsHistoryUrl`?page=$_pageA4&windowDays=90").Content
    $_do2b = (Invoke-ScRead -Url "$scrsHistoryUrl`?page=$_pageA4&windowDays=90").Content
    if ($_do2a -eq $_do2b) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host "  FAIL (responses differ)" -ForegroundColor Red; Hammer-Record FAIL }
}

if ($scrsSeedSkipped) {
    Write-Host "SKIP EM-01..EM-02 (seed failed)" -ForegroundColor DarkYellow; 1..2 | ForEach-Object { Hammer-Record SKIP }
} else {
    Write-Host "Testing: EM-01 empty target overview" -NoNewline
    $_em1 = Invoke-ScRead -Url "$Base/api/owned-performance/search-console/targets/$scrsEmptyTargetId/performance-overview"
    $_em1d = ($_em1.Content | ConvertFrom-Json).data
    if ($_em1.StatusCode -eq 200 -and $_em1d.summary.totalClicks -eq 0 -and $_em1d.topPages.Count -eq 0) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host "  FAIL" -ForegroundColor Red; Hammer-Record FAIL }

    Write-Host "Testing: EM-02 empty target page history" -NoNewline
    $_emptyPage = [System.Uri]::EscapeDataString("https://www.scrs-empty-$scrsRunId.com/old-page")
    $_em2 = Invoke-ScRead -Url "$Base/api/owned-performance/search-console/targets/$scrsEmptyTargetId/page-performance-history?page=$_emptyPage"
    $_em2d = ($_em2.Content | ConvertFrom-Json).data
    if ($_em2.StatusCode -eq 200 -and $_em2d.series.Count -eq 0 -and $_em2d.summary.dayCount -eq 0) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host "  FAIL" -ForegroundColor Red; Hammer-Record FAIL }
}

if ($script:StandaloneMode) {
    Write-Host ""
    Write-Host "=== SUMMARY ===" -ForegroundColor Yellow
    Write-Host ("PASS: " + $script:PassCount) -ForegroundColor Green
    Write-Host ("FAIL: " + $script:FailCount) -ForegroundColor Red
    Write-Host ("SKIP: " + $script:SkipCount) -ForegroundColor DarkYellow
    if ($script:FailCount -eq 0) { exit 0 } else { exit 1 }
}

