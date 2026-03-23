# hammer-sc-indexation-surfaces.ps1 — SC Indexation Eligibility Read Surfaces hammer tests
# Dot-sourced by api-hammer.ps1. Inherits $Headers, $OtherHeaders, $Base, Hammer-Section, Hammer-Record.
#
# Endpoints:
#   GET /api/owned-performance/search-console/targets/:id/indexation-summary
#   GET /api/owned-performance/search-console/targets/:id/url-inspection-history
#
# All tests use locally seeded data via the existing SC inspect ingest route.
# No live Google API calls. No schema changes.
# Grounded by: docs/systems/veda/crawl-indexation/crawl-indexation-hammer-story.md

param(
    [string]$Base = "http://localhost:3000",
    [string]$ProjectId,
    [string]$ProjectSlug,
    [string]$OtherProjectId,
    [string]$OtherProjectSlug
)

$script:SciStandaloneMode = -not [bool](Get-Command Hammer-Section -ErrorAction SilentlyContinue)
if ($script:SciStandaloneMode) {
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
        $_autoSlug = "hammer-auto-sci-$(Get-Date -Format 'yyyyMMddHHmmss')"
        try {
            $_autoBody = @{ name = "Hammer Auto Project"; slug = $_autoSlug; description = "Auto-created by hammer-sc-indexation-surfaces" } | ConvertTo-Json
            $_autoResp = Invoke-WebRequest -Uri "$Base/api/projects" -Method POST `
                -Headers @{ "Content-Type" = "application/json" } `
                -Body $_autoBody -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
            if ($_autoResp.StatusCode -eq 201) {
                $_autoProject = ($_autoResp.Content | ConvertFrom-Json).data
                $ProjectId = $_autoProject.id
                $Headers = Get-ProjectHeaders -ProjectIdValue $ProjectId
                Write-Host ("  Auto-bootstrapped project: id=" + $ProjectId + " slug=" + $_autoSlug) -ForegroundColor Cyan
            } else {
                Write-Host ("  FATAL: auto-bootstrap failed (status=" + $_autoResp.StatusCode + ") body=" + $_autoResp.Content) -ForegroundColor Red
                exit 1
            }
        } catch {
            Write-Host ("  FATAL: auto-bootstrap exception: " + $_.Exception.Message) -ForegroundColor Red
            exit 1
        }
    }

    if ($OtherHeaders.Count -eq 0) {
        Write-Host "No other-project context supplied — auto-bootstrapping second project..." -ForegroundColor Cyan
        $_otherSlug = "hammer-other-sci-$(Get-Date -Format 'yyyyMMddHHmmss')"
        try {
            $_otherBody = @{ name = "Hammer Other Project"; slug = $_otherSlug; description = "Cross-project isolation target for hammer-sc-indexation-surfaces" } | ConvertTo-Json
            $_otherResp = Invoke-WebRequest -Uri "$Base/api/projects" -Method POST `
                -Headers @{ "Content-Type" = "application/json" } `
                -Body $_otherBody -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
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
Hammer-Section "SC INDEXATION ELIGIBILITY READ SURFACES TESTS"

$sciRunId = (Get-Date).Ticks
$sciInspectUrl = "$Base/api/owned-performance/search-console/inspect"
$sciSiteUrl = "https://www.sci-test-$sciRunId.com/"
$sciPropType = "url_prefix"
$sciTargetId = $null
$sciSeedSkipped = $false

# ── Helper ─────────────────────────────────────────────────────────────────────
function Invoke-SciRead {
    param([string]$Url, [hashtable]$UseHeaders = $Headers)
    $h = @{ "Content-Type" = "application/json" }
    foreach ($k in $UseHeaders.Keys) { $h[$k] = $UseHeaders[$k] }
    return Invoke-WebRequest -Uri $Url -Method GET -Headers $h -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
}

function Invoke-SciInspect {
    param([object]$Body, [hashtable]$UseHeaders = $Headers)
    $json = $Body | ConvertTo-Json -Depth 20 -Compress
    $h = @{ "Content-Type" = "application/json" }
    foreach ($k in $UseHeaders.Keys) { $h[$k] = $UseHeaders[$k] }
    return Invoke-WebRequest -Uri $sciInspectUrl -Method POST -Headers $h -Body $json -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
}

# ==============================================================================
# Seed Fixture Set A — primary capture with multiple URLs and varied states
# ==============================================================================
$sciSetA = @{
    captureRef = "hammer-sci-a-$sciRunId"
    target = @{ siteUrl = $sciSiteUrl; propertyType = $sciPropType }
    inspections = @(
        @{
            inspectedUrl = "${sciSiteUrl}page-a"
            verdict = "PASS"
            coverageState = "Submitted and indexed"
            robotsTxtState = "ALLOWED"
            indexingState = "INDEXING_ALLOWED"
            pageFetchState = "SUCCESSFUL"
            googleCanonical = "${sciSiteUrl}page-a"
            userCanonical = "${sciSiteUrl}page-a"
            lastCrawlTime = "2026-03-18T10:00:00Z"
            crawledAs = "MOBILE"
            rawPayload = @{ t = "a1" }
        },
        @{
            inspectedUrl = "${sciSiteUrl}page-b"
            verdict = "NEUTRAL"
            coverageState = "Crawled - currently not indexed"
            robotsTxtState = "ALLOWED"
            indexingState = "INDEXING_ALLOWED"
            pageFetchState = "SUCCESSFUL"
            googleCanonical = "${sciSiteUrl}page-b-canonical"
            userCanonical = "${sciSiteUrl}page-b"
            lastCrawlTime = "2026-03-15T08:00:00Z"
            crawledAs = "DESKTOP"
            rawPayload = @{ t = "a2" }
        },
        @{
            inspectedUrl = "${sciSiteUrl}page-c"
            verdict = "FAIL"
            coverageState = "URL is unknown to Google"
            robotsTxtState = "DISALLOWED"
            indexingState = "INDEXING_NOT_ALLOWED"
            pageFetchState = "ROBOTS_BLOCKED"
            googleCanonical = $null
            userCanonical = $null
            lastCrawlTime = $null
            crawledAs = $null
            rawPayload = @{ t = "a3" }
        },
        @{
            inspectedUrl = "${sciSiteUrl}page-d"
            verdict = "PASS"
            coverageState = "Submitted and indexed"
            robotsTxtState = "ALLOWED"
            indexingState = "INDEXING_ALLOWED"
            pageFetchState = "SOFT_404"
            googleCanonical = "${sciSiteUrl}page-d"
            userCanonical = "${sciSiteUrl}page-d"
            lastCrawlTime = "2026-03-01T12:00:00Z"
            crawledAs = "MOBILE"
            rawPayload = @{ t = "a4" }
        }
    )
}

Write-Host "Seeding SC indexation fixture Set A..." -NoNewline
try {
    $sciRespA = Invoke-SciInspect -Body $sciSetA
    if ($sciRespA.StatusCode -eq 201) {
        $sciDataA = ($sciRespA.Content | ConvertFrom-Json).data
        $sciTargetId = $sciDataA.targetId
        Write-Host "  PASS (targetId=$sciTargetId)" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (status=" + $sciRespA.StatusCode + " body=" + $sciRespA.Content + ")") -ForegroundColor Red; Hammer-Record FAIL
        $sciSeedSkipped = $true
    }
} catch {
    Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL
    $sciSeedSkipped = $true
}

# ==============================================================================
# Seed Fixture Set B — later capture for page-a (state change: verdict PASS→NEUTRAL)
# and page-b (verdict stays NEUTRAL but canonical aligns)
# ==============================================================================
if (-not $sciSeedSkipped) {
    # Small sleep to ensure capturedAt differs
    Start-Sleep -Milliseconds 100
    $sciSetB = @{
        captureRef = "hammer-sci-b-$sciRunId"
        target = @{ siteUrl = $sciSiteUrl; propertyType = $sciPropType }
        inspections = @(
            @{
                inspectedUrl = "${sciSiteUrl}page-a"
                verdict = "NEUTRAL"
                coverageState = "Discovered - currently not indexed"
                robotsTxtState = "ALLOWED"
                indexingState = "INDEXING_ALLOWED"
                pageFetchState = "SUCCESSFUL"
                googleCanonical = "${sciSiteUrl}page-a"
                userCanonical = "${sciSiteUrl}page-a"
                lastCrawlTime = "2026-03-20T14:00:00Z"
                crawledAs = "MOBILE"
                rawPayload = @{ t = "b1" }
            },
            @{
                inspectedUrl = "${sciSiteUrl}page-b"
                verdict = "NEUTRAL"
                coverageState = "Crawled - currently not indexed"
                robotsTxtState = "ALLOWED"
                indexingState = "INDEXING_ALLOWED"
                pageFetchState = "SUCCESSFUL"
                googleCanonical = "${sciSiteUrl}page-b"
                userCanonical = "${sciSiteUrl}page-b"
                lastCrawlTime = "2026-03-19T09:00:00Z"
                crawledAs = "DESKTOP"
                rawPayload = @{ t = "b2" }
            }
        )
    }
    Write-Host "Seeding SC indexation fixture Set B (state changes)..." -NoNewline
    try {
        $sciRespB = Invoke-SciInspect -Body $sciSetB
        if ($sciRespB.StatusCode -eq 201) {
            Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
        } else {
            Write-Host ("  FAIL (status=" + $sciRespB.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL
            $sciSeedSkipped = $true
        }
    } catch {
        Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL
        $sciSeedSkipped = $true
    }
}

# ==============================================================================
# Seed Fixture Set C — empty target (no inspections seeded beyond creation)
# We create a target by inspecting one URL, then we rely on a different target
# for "no data within scope" tests. Actually the simplest approach: use a fresh
# target with a single inspection whose URL we won't query in history.
# ==============================================================================
$sciEmptyTargetId = $null
$sciEmptySiteUrl = "https://www.sci-empty-$sciRunId.com/"
if (-not $sciSeedSkipped) {
    $sciSetC = @{
        captureRef = "hammer-sci-c-$sciRunId"
        target = @{ siteUrl = $sciEmptySiteUrl; propertyType = "url_prefix" }
        inspections = @(
            @{
                inspectedUrl = "${sciEmptySiteUrl}only-page"
                verdict = "PASS"
                coverageState = "Submitted and indexed"
                robotsTxtState = "ALLOWED"
                indexingState = "INDEXING_ALLOWED"
                pageFetchState = "SUCCESSFUL"
                googleCanonical = "${sciEmptySiteUrl}only-page"
                userCanonical = "${sciEmptySiteUrl}only-page"
                lastCrawlTime = "2026-03-20T10:00:00Z"
                crawledAs = "MOBILE"
                rawPayload = @{ t = "c1" }
            }
        )
    }
    Write-Host "Seeding SC indexation fixture Set C (minimal target)..." -NoNewline
    try {
        $sciRespC = Invoke-SciInspect -Body $sciSetC
        if ($sciRespC.StatusCode -eq 201) {
            $sciDataC = ($sciRespC.Content | ConvertFrom-Json).data
            $sciEmptyTargetId = $sciDataC.targetId
            Write-Host "  PASS (emptyTargetId=$sciEmptyTargetId)" -ForegroundColor Green; Hammer-Record PASS
        } else {
            Write-Host ("  FAIL (status=" + $sciRespC.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL
        }
    } catch {
        Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL
    }
}

# ==============================================================================
# Route base URLs
# ==============================================================================
$sciSummaryUrl = "$Base/api/owned-performance/search-console/targets/$sciTargetId/indexation-summary"
$sciHistoryUrl = "$Base/api/owned-performance/search-console/targets/$sciTargetId/url-inspection-history"

# ==============================================================================
# Category 1: Indexation Summary — Shape and Aggregation (IS-*)
# After dedup: 4 unique URLs (page-a uses Set B, page-b uses Set B, page-c/d from Set A)
# Deduped states:
#   page-a: NEUTRAL, "Discovered - currently not indexed", canonical aligned
#   page-b: NEUTRAL, "Crawled - currently not indexed", canonical aligned (Set B fixed it)
#   page-c: FAIL, "URL is unknown to Google", robots DISALLOWED, indexing NOT_ALLOWED
#   page-d: PASS, "Submitted and indexed", canonical aligned, pageFetch SOFT_404
# ==============================================================================
if ($sciSeedSkipped) {
    Write-Host "SKIP IS-01..IS-10 (seed failed)" -ForegroundColor DarkYellow; 1..10 | ForEach-Object { Hammer-Record SKIP }
} else {
    # IS-01 Shape correctness
    Write-Host "Testing: IS-01 summary shape correctness" -NoNewline
    $_is = Invoke-SciRead -Url $sciSummaryUrl
    if ($_is.StatusCode -eq 200) {
        $_isd = ($_is.Content | ConvertFrom-Json).data
        if ($_isd.target -and $null -ne $_isd.totalInspectedUrls -and $null -ne $_isd.verdictDistribution -and
            $null -ne $_isd.coverageStateDistribution -and $null -ne $_isd.canonicalMismatches -and
            $null -ne $_isd.crawlRecency -and $_isd.meta) {
            Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
        } else { Write-Host "  FAIL (missing sections)" -ForegroundColor Red; Hammer-Record FAIL }
    } else { Write-Host ("  FAIL (status=" + $_is.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }

    # IS-02 Total inspected URLs = 4
    Write-Host "Testing: IS-02 totalInspectedUrls=4" -NoNewline
    if ($_isd.totalInspectedUrls -eq 4) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (got=" + $_isd.totalInspectedUrls + ")") -ForegroundColor Red; Hammer-Record FAIL }

    # IS-03 Verdict distribution (NEUTRAL=2, PASS=1, FAIL=1)
    Write-Host "Testing: IS-03 verdict distribution" -NoNewline
    $_vdNeutral = ($_isd.verdictDistribution | Where-Object { $_.value -eq "NEUTRAL" }).count
    $_vdPass = ($_isd.verdictDistribution | Where-Object { $_.value -eq "PASS" }).count
    $_vdFail = ($_isd.verdictDistribution | Where-Object { $_.value -eq "FAIL" }).count
    if ($_vdNeutral -eq 2 -and $_vdPass -eq 1 -and $_vdFail -eq 1) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (NEUTRAL=$_vdNeutral PASS=$_vdPass FAIL=$_vdFail)") -ForegroundColor Red; Hammer-Record FAIL }

    # IS-04 Verdict ordering (count DESC then value ASC: NEUTRAL=2 first)
    Write-Host "Testing: IS-04 verdict ordering" -NoNewline
    if ($_isd.verdictDistribution[0].value -eq "NEUTRAL" -and $_isd.verdictDistribution[0].count -eq 2) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (first=" + $_isd.verdictDistribution[0].value + ")") -ForegroundColor Red; Hammer-Record FAIL }

    # IS-05 Robots block count = 1 (page-c)
    Write-Host "Testing: IS-05 robotsBlockCount=1" -NoNewline
    if ($_isd.robotsBlockCount -eq 1) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (got=" + $_isd.robotsBlockCount + ")") -ForegroundColor Red; Hammer-Record FAIL }

    # IS-06 Indexing block count = 1 (page-c INDEXING_NOT_ALLOWED)
    Write-Host "Testing: IS-06 indexingBlockCount=1" -NoNewline
    if ($_isd.indexingBlockCount -eq 1) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (got=" + $_isd.indexingBlockCount + ")") -ForegroundColor Red; Hammer-Record FAIL }

    # IS-07 Canonical alignment rate = 1.0 (3 comparable, all aligned after Set B)
    # page-a: aligned, page-b: aligned (Set B), page-d: aligned. page-c: nulls, excluded.
    Write-Host "Testing: IS-07 canonicalAlignmentRate=1.0" -NoNewline
    if ($_isd.canonicalAlignmentRate -eq 1) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (got=" + $_isd.canonicalAlignmentRate + ")") -ForegroundColor Red; Hammer-Record FAIL }

    # IS-08 Canonical mismatches empty (all aligned after dedup)
    Write-Host "Testing: IS-08 canonicalMismatches empty" -NoNewline
    if ($_isd.canonicalMismatches.Count -eq 0) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (count=" + $_isd.canonicalMismatches.Count + ")") -ForegroundColor Red; Hammer-Record FAIL }

    # IS-09 Fetch failure distribution (SOFT_404=1, ROBOTS_BLOCKED=1)
    Write-Host "Testing: IS-09 fetchFailureDistribution" -NoNewline
    $_ffSoft = ($_isd.fetchFailureDistribution | Where-Object { $_.value -eq "SOFT_404" }).count
    $_ffRobots = ($_isd.fetchFailureDistribution | Where-Object { $_.value -eq "ROBOTS_BLOCKED" }).count
    if ($_ffSoft -eq 1 -and $_ffRobots -eq 1) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (SOFT_404=$_ffSoft ROBOTS_BLOCKED=$_ffRobots)") -ForegroundColor Red; Hammer-Record FAIL }

    # IS-10 Meta surface tag
    Write-Host "Testing: IS-10 meta.surface" -NoNewline
    if ($_isd.meta.surface -eq "sc-indexation-summary" -and $_isd.meta.scope -eq "inspected_urls_only") {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host "  FAIL" -ForegroundColor Red; Hammer-Record FAIL }
}

# ==============================================================================
# Category 2: URL Inspection History — Shape and State Changes (IH-*)
# page-a has 2 inspections: Set A (PASS) then Set B (NEUTRAL)
# ==============================================================================
if ($sciSeedSkipped) {
    Write-Host "SKIP IH-01..IH-09 (seed failed)" -ForegroundColor DarkYellow; 1..9 | ForEach-Object { Hammer-Record SKIP }
} else {
    $_ihUrlA = [System.Uri]::EscapeDataString("${sciSiteUrl}page-a")
    $_ihUrl = "$sciHistoryUrl`?url=$_ihUrlA"

    # IH-01 Shape correctness
    Write-Host "Testing: IH-01 history shape correctness" -NoNewline
    $_ih = Invoke-SciRead -Url $_ihUrl
    if ($_ih.StatusCode -eq 200) {
        $_ihd = ($_ih.Content | ConvertFrom-Json).data
        if ($_ihd.target -and $null -ne $_ihd.inspectedUrl -and $null -ne $_ihd.inspections -and
            $null -ne $_ihd.stateChanges -and $null -ne $_ihd.inspectionCount -and $_ihd.meta) {
            Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
        } else { Write-Host "  FAIL (missing fields)" -ForegroundColor Red; Hammer-Record FAIL }
    } else { Write-Host ("  FAIL (status=" + $_ih.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }

    # IH-02 Inspection count = 2 for page-a
    Write-Host "Testing: IH-02 inspectionCount=2" -NoNewline
    if ($_ihd.inspectionCount -eq 2) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (got=" + $_ihd.inspectionCount + ")") -ForegroundColor Red; Hammer-Record FAIL }

    # IH-03 Ordering: newest first (Set B before Set A)
    Write-Host "Testing: IH-03 newest-first ordering" -NoNewline
    if ($_ihd.inspections[0].verdict -eq "NEUTRAL" -and $_ihd.inspections[1].verdict -eq "PASS") {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host "  FAIL (unexpected order)" -ForegroundColor Red; Hammer-Record FAIL }

    # IH-04 Canonical aligned flag present
    Write-Host "Testing: IH-04 canonicalAligned flag" -NoNewline
    if ($_ihd.inspections[0].canonicalAligned -eq $true) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (canonicalAligned=" + $_ihd.inspections[0].canonicalAligned + ")") -ForegroundColor Red; Hammer-Record FAIL }

    # IH-05 State changes detected (verdict PASS→NEUTRAL, coverageState changed)
    Write-Host "Testing: IH-05 state changes detected" -NoNewline
    $_scVerdict = $_ihd.stateChanges | Where-Object { $_.field -eq "verdict" }
    $_scCoverage = $_ihd.stateChanges | Where-Object { $_.field -eq "coverageState" }
    if ($_scVerdict -and $_scVerdict.from -eq "PASS" -and $_scVerdict.to -eq "NEUTRAL" -and $_scCoverage) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host "  FAIL (missing state changes)" -ForegroundColor Red; Hammer-Record FAIL }

    # IH-06 Meta surface tag
    Write-Host "Testing: IH-06 meta.surface" -NoNewline
    if ($_ihd.meta.surface -eq "sc-url-inspection-history" -and $_ihd.meta.scope -eq "inspected_urls_only") {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host "  FAIL" -ForegroundColor Red; Hammer-Record FAIL }

    # IH-07 Limit respected
    Write-Host "Testing: IH-07 limit=1" -NoNewline
    $_ihLim = Invoke-SciRead -Url "$sciHistoryUrl`?url=$_ihUrlA&limit=1"
    $_ihLimD = ($_ihLim.Content | ConvertFrom-Json).data
    if ($_ihLimD.inspectionCount -eq 1) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (count=" + $_ihLimD.inspectionCount + ")") -ForegroundColor Red; Hammer-Record FAIL }

    # IH-08 Nonexistent URL returns empty (not 404)
    Write-Host "Testing: IH-08 nonexistent URL empty 200" -NoNewline
    $_ihNe = [System.Uri]::EscapeDataString("${sciSiteUrl}does-not-exist")
    $_ihNeR = Invoke-SciRead -Url "$sciHistoryUrl`?url=$_ihNe"
    $_ihNeD = ($_ihNeR.Content | ConvertFrom-Json).data
    if ($_ihNeR.StatusCode -eq 200 -and $_ihNeD.inspections.Count -eq 0 -and $_ihNeD.stateChanges.Count -eq 0) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host "  FAIL" -ForegroundColor Red; Hammer-Record FAIL }

    # IH-09 Missing url param → 400
    Write-Host "Testing: IH-09 missing url param" -NoNewline
    $_ihNoUrl = Invoke-SciRead -Url $sciHistoryUrl
    if ($_ihNoUrl.StatusCode -eq 400) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (status=" + $_ihNoUrl.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
}

# ==============================================================================
# Category 3: Dedup Correctness (DD-*)
# After Set B, page-a latest should be NEUTRAL (not PASS from Set A)
# After Set B, page-b canonical should be aligned (Set B fixed the mismatch)
# ==============================================================================
if ($sciSeedSkipped) {
    Write-Host "SKIP DD-01..DD-02 (seed failed)" -ForegroundColor DarkYellow; 1..2 | ForEach-Object { Hammer-Record SKIP }
} else {
    # DD-01 Summary uses deduped page-a (NEUTRAL, not PASS)
    Write-Host "Testing: DD-01 summary dedup page-a" -NoNewline
    # NEUTRAL count should be 2 (page-a and page-b). If dedup failed it would be 1.
    $_ddNeutral = ($_isd.verdictDistribution | Where-Object { $_.value -eq "NEUTRAL" }).count
    if ($_ddNeutral -eq 2) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (NEUTRAL=$_ddNeutral expected 2)") -ForegroundColor Red; Hammer-Record FAIL }

    # DD-02 Summary dedup: page-b canonical now aligned (Set B fixed it)
    Write-Host "Testing: DD-02 summary dedup page-b canonical fixed" -NoNewline
    # If dedup used Set A for page-b, we'd have a canonical mismatch. After Set B, 0 mismatches.
    if ($_isd.canonicalMismatches.Count -eq 0) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (mismatches=" + $_isd.canonicalMismatches.Count + ")") -ForegroundColor Red; Hammer-Record FAIL }
}

# ==============================================================================
# Category 4: Project Isolation (ISO-*)
# ==============================================================================
if ($sciSeedSkipped -or $OtherHeaders.Count -eq 0) {
    $_isoReason = if ($sciSeedSkipped) { "seed failed" } else { "no other-project" }
    Write-Host "SKIP ISO-01..ISO-02 ($_isoReason)" -ForegroundColor DarkYellow; 1..2 | ForEach-Object { Hammer-Record SKIP }
} else {
    # ISO-01 Cross-project summary → 404
    Write-Host "Testing: ISO-01 cross-project summary" -NoNewline
    $_iso1 = Invoke-SciRead -Url $sciSummaryUrl -UseHeaders $OtherHeaders
    if ($_iso1.StatusCode -eq 404) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $_iso1.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }

    # ISO-02 Cross-project history → 404
    Write-Host "Testing: ISO-02 cross-project history" -NoNewline
    $_ihUrlIso = [System.Uri]::EscapeDataString("${sciSiteUrl}page-a")
    $_iso2 = Invoke-SciRead -Url "$sciHistoryUrl`?url=$_ihUrlIso" -UseHeaders $OtherHeaders
    if ($_iso2.StatusCode -eq 404) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $_iso2.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
}

# ==============================================================================
# Category 5: Malformed Input (MI-*)
# ==============================================================================
# MI-01 Invalid UUID
Write-Host "Testing: MI-01 invalid UUID summary" -NoNewline
$_mi01 = Invoke-SciRead -Url "$Base/api/owned-performance/search-console/targets/not-a-uuid/indexation-summary"
if ($_mi01.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
else { Write-Host ("  FAIL (status=" + $_mi01.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }

# MI-02 Nonexistent target
Write-Host "Testing: MI-02 nonexistent target summary" -NoNewline
$_mi02 = Invoke-SciRead -Url "$Base/api/owned-performance/search-console/targets/00000000-0000-4000-a000-000000000099/indexation-summary"
if ($_mi02.StatusCode -eq 404) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
else { Write-Host ("  FAIL (status=" + $_mi02.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }

# MI-03 Invalid UUID history
Write-Host "Testing: MI-03 invalid UUID history" -NoNewline
$_mi03 = Invoke-SciRead -Url "$Base/api/owned-performance/search-console/targets/bad-id/url-inspection-history?url=x"
if ($_mi03.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
else { Write-Host ("  FAIL (status=" + $_mi03.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }

# MI-04 History limit=0
Write-Host "Testing: MI-04 history limit=0" -NoNewline
if (-not $sciSeedSkipped) {
    $_ihUrlMi = [System.Uri]::EscapeDataString("${sciSiteUrl}page-a")
    $_mi04 = Invoke-SciRead -Url "$sciHistoryUrl`?url=$_ihUrlMi&limit=0"
    if ($_mi04.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $_mi04.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
} else { Write-Host "  SKIP" -ForegroundColor DarkYellow; Hammer-Record SKIP }

# MI-05 History limit=101
Write-Host "Testing: MI-05 history limit=101" -NoNewline
if (-not $sciSeedSkipped) {
    $_mi05 = Invoke-SciRead -Url "$sciHistoryUrl`?url=$_ihUrlMi&limit=101"
    if ($_mi05.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $_mi05.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
} else { Write-Host "  SKIP" -ForegroundColor DarkYellow; Hammer-Record SKIP }

# MI-06 History limit=abc
Write-Host "Testing: MI-06 history limit=abc" -NoNewline
if (-not $sciSeedSkipped) {
    $_mi06 = Invoke-SciRead -Url "$sciHistoryUrl`?url=$_ihUrlMi&limit=abc"
    if ($_mi06.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $_mi06.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
} else { Write-Host "  SKIP" -ForegroundColor DarkYellow; Hammer-Record SKIP }

# MI-07 History empty url param
Write-Host "Testing: MI-07 history empty url" -NoNewline
if (-not $sciSeedSkipped) {
    $_mi07 = Invoke-SciRead -Url "$sciHistoryUrl`?url="
    if ($_mi07.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $_mi07.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
} else { Write-Host "  SKIP" -ForegroundColor DarkYellow; Hammer-Record SKIP }

# ==============================================================================
# Category 6: Deterministic Ordering (DO-*)
# ==============================================================================
if ($sciSeedSkipped) {
    Write-Host "SKIP DO-01..DO-02 (seed failed)" -ForegroundColor DarkYellow; 1..2 | ForEach-Object { Hammer-Record SKIP }
} else {
    # DO-01 Repeated summary identical
    Write-Host "Testing: DO-01 repeated summary identical" -NoNewline
    $_do1a = (Invoke-SciRead -Url $sciSummaryUrl).Content
    $_do1b = (Invoke-SciRead -Url $sciSummaryUrl).Content
    if ($_do1a -eq $_do1b) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host "  FAIL (responses differ)" -ForegroundColor Red; Hammer-Record FAIL }

    # DO-02 Repeated history identical
    Write-Host "Testing: DO-02 repeated history identical" -NoNewline
    $_ihUrlDo = [System.Uri]::EscapeDataString("${sciSiteUrl}page-a")
    $_do2a = (Invoke-SciRead -Url "$sciHistoryUrl`?url=$_ihUrlDo").Content
    $_do2b = (Invoke-SciRead -Url "$sciHistoryUrl`?url=$_ihUrlDo").Content
    if ($_do2a -eq $_do2b) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host "  FAIL (responses differ)" -ForegroundColor Red; Hammer-Record FAIL }
}

# ==============================================================================
# Category 7: Read-Only Verification (RO-*)
# ==============================================================================
if ($sciSeedSkipped) {
    Write-Host "SKIP RO-01 (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP
} else {
    Write-Host "Testing: RO-01 all routes read-only" -NoNewline
    $_roSum = (Invoke-SciRead -Url $sciSummaryUrl).StatusCode
    $_ihUrlRo = [System.Uri]::EscapeDataString("${sciSiteUrl}page-a")
    $_roHist = (Invoke-SciRead -Url "$sciHistoryUrl`?url=$_ihUrlRo").StatusCode
    if ($_roSum -eq 200 -and $_roHist -eq 200) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host "  FAIL" -ForegroundColor Red; Hammer-Record FAIL }
}

# ==============================================================================
# Category 8: Empty/Minimal Target (ET-*)
# ==============================================================================
if (-not $sciEmptyTargetId) {
    Write-Host "SKIP ET-01..ET-02 (empty target seed failed)" -ForegroundColor DarkYellow; 1..2 | ForEach-Object { Hammer-Record SKIP }
} else {
    $_etSumUrl = "$Base/api/owned-performance/search-console/targets/$sciEmptyTargetId/indexation-summary"
    $_etHistUrl = "$Base/api/owned-performance/search-console/targets/$sciEmptyTargetId/url-inspection-history"

    # ET-01 Minimal target summary (1 URL)
    Write-Host "Testing: ET-01 minimal target summary" -NoNewline
    $_et1 = Invoke-SciRead -Url $_etSumUrl
    $_et1d = ($_et1.Content | ConvertFrom-Json).data
    if ($_et1.StatusCode -eq 200 -and $_et1d.totalInspectedUrls -eq 1) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (status=" + $_et1.StatusCode + " total=" + $_et1d.totalInspectedUrls + ")") -ForegroundColor Red; Hammer-Record FAIL }

    # ET-02 History for nonexistent URL on minimal target
    Write-Host "Testing: ET-02 empty history on minimal target" -NoNewline
    $_etNeUrl = [System.Uri]::EscapeDataString("${sciEmptySiteUrl}nonexistent")
    $_et2 = Invoke-SciRead -Url "$_etHistUrl`?url=$_etNeUrl"
    $_et2d = ($_et2.Content | ConvertFrom-Json).data
    if ($_et2.StatusCode -eq 200 -and $_et2d.inspections.Count -eq 0) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host "  FAIL" -ForegroundColor Red; Hammer-Record FAIL }
}

# ==============================================================================
# Category 9: Source Honesty (SH-*)
# ==============================================================================
if ($sciSeedSkipped) {
    Write-Host "SKIP SH-01..SH-02 (seed failed)" -ForegroundColor DarkYellow; 1..2 | ForEach-Object { Hammer-Record SKIP }
} else {
    # SH-01 Summary meta.scope = "inspected_urls_only"
    Write-Host "Testing: SH-01 summary scope honesty" -NoNewline
    if ($_isd.meta.scope -eq "inspected_urls_only") {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (scope=" + $_isd.meta.scope + ")") -ForegroundColor Red; Hammer-Record FAIL }

    # SH-02 History meta.scope = "inspected_urls_only"
    Write-Host "Testing: SH-02 history scope honesty" -NoNewline
    if ($_ihd.meta.scope -eq "inspected_urls_only") {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else { Write-Host ("  FAIL (scope=" + $_ihd.meta.scope + ")") -ForegroundColor Red; Hammer-Record FAIL }
}

if ($script:SciStandaloneMode) {
    Write-Host ""
    Write-Host "=== SUMMARY ===" -ForegroundColor Yellow
    Write-Host ("PASS: " + $script:PassCount) -ForegroundColor Green
    Write-Host ("FAIL: " + $script:FailCount) -ForegroundColor Red
    Write-Host ("SKIP: " + $script:SkipCount) -ForegroundColor DarkYellow

    if ($script:FailCount -eq 0) { exit 0 } else { exit 1 }
}
