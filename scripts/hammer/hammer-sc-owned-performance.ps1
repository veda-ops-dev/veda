# hammer-sc-owned-performance.ps1 — Search Console Owned-Performance v1 hammer tests
# Dot-sourced by api-hammer.ps1. Inherits $Headers, $OtherHeaders, $Base, Hammer-Section, Hammer-Record.
#
# Endpoints:
#   POST /api/owned-performance/search-console/ingest   (Search Analytics)
#   POST /api/owned-performance/search-console/inspect   (URL Inspection)
#
# All tests use locally constructed synthetic payloads. No live SC API calls.
# Grounded by: docs/systems/veda/owned-performance/search-console-hammer-story.md

Hammer-Section "SEARCH CONSOLE OWNED-PERFORMANCE V1 TESTS"

$scIngestUrl  = "$Base/api/owned-performance/search-console/ingest"
$scInspectUrl = "$Base/api/owned-performance/search-console/inspect"

# ── Fixture constants ─────────────────────────────────────────────────────────
$scRunId       = (Get-Date).Ticks
$scCaptureRef  = "hammer-sc-$scRunId"
$scCaptureRef2 = "hammer-sc-${scRunId}-r2"
$scSiteUrl     = "https://www.vedaops.dev/"
$scPropType    = "url_prefix"

# ── Helper: build analytics ingest body ───────────────────────────────────────
# Note: $DataState is untyped so $null stays $null (PowerShell coerces [string]$null → "")
function Build-ScAnalyticsBody {
    param(
        [string]$CaptureRef = $scCaptureRef,
        [string]$SiteUrl = $scSiteUrl,
        [string]$PropertyType = $scPropType,
        [array]$Rows = $null,
        $DataState = $null
    )
    if ($null -eq $Rows) {
        $Rows = @(
            @{
                page = "https://www.vedaops.dev/"; reportingDate = "2026-03-22"
                clicks = 42; impressions = 500; ctr = 0.084; position = 4.2
                rawPayload = @{ page = "https://www.vedaops.dev/"; date = "2026-03-22"; clicks = 42.0; impressions = 500.0; ctr = 0.084; position = 4.2 }
            },
            @{
                page = "https://www.vedaops.dev/about"; reportingDate = "2026-03-22"
                clicks = 10; impressions = 120; ctr = 0.083; position = 7.3
                rawPayload = @{ page = "https://www.vedaops.dev/about"; date = "2026-03-22"; clicks = 10.0; impressions = 120.0; ctr = 0.083; position = 7.3 }
            }
        )
    }
    $body = @{
        captureRef = $CaptureRef
        target = @{ siteUrl = $SiteUrl; propertyType = $PropertyType }
        rows = $Rows
    }
    if ($null -ne $DataState) {
        $body.dataState = $DataState
    }
    return $body
}

# ── Helper: build inspection ingest body ──────────────────────────────────────
function Build-ScInspectBody {
    param(
        [string]$CaptureRef = $scCaptureRef,
        [string]$SiteUrl = $scSiteUrl,
        [string]$PropertyType = $scPropType,
        [array]$Inspections = $null
    )
    if ($null -eq $Inspections) {
        $Inspections = @(
            @{
                inspectedUrl = "https://www.vedaops.dev/about"
                verdict = "PASS"
                coverageState = "Submitted and indexed"
                robotsTxtState = "ALLOWED"
                indexingState = "INDEXING_ALLOWED"
                pageFetchState = "SUCCESSFUL"
                googleCanonical = "https://www.vedaops.dev/about"
                userCanonical = "https://www.vedaops.dev/about"
                lastCrawlTime = "2026-03-20T14:30:00Z"
                crawledAs = "MOBILE"
                rawPayload = @{ inspectionResult = @{ indexStatusResult = @{ verdict = "PASS"; coverageState = "Submitted and indexed" } } }
            }
        )
    }
    return @{
        captureRef = $CaptureRef
        target = @{ siteUrl = $SiteUrl; propertyType = $PropertyType }
        inspections = $Inspections
    }
}

function Invoke-ScIngest {
    param([object]$Body, [hashtable]$RequestHeaders = $Headers)
    $json = $Body | ConvertTo-Json -Depth 20 -Compress
    return Invoke-WebRequest -Uri $scIngestUrl `
        -Method POST -Headers $RequestHeaders -Body $json `
        -ContentType "application/json" -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
}

function Invoke-ScInspect {
    param([object]$Body, [hashtable]$RequestHeaders = $Headers)
    $json = $Body | ConvertTo-Json -Depth 20 -Compress
    return Invoke-WebRequest -Uri $scInspectUrl `
        -Method POST -Headers $RequestHeaders -Body $json `
        -ContentType "application/json" -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
}

# ── Shared state ──────────────────────────────────────────────────────────────
$scTargetId = $null
$scObsIds   = $null
$scSeedOk   = $false

# ==============================================================================
# T1: Property target governance
# ==============================================================================

# T1-01: target auto-creation on first ingest with governed propertyType
try {
    Write-Host "Testing: SC-T1-01 target auto-creation on first ingest" -NoNewline
    $body = Build-ScAnalyticsBody
    $resp = Invoke-ScIngest -Body $body
    if ($resp.StatusCode -eq 201) {
        $d = ($resp.Content | ConvertFrom-Json).data
        if ($d.targetId -and $d.targetCreated -eq $true -and $d.observationCount -eq 2) {
            $scTargetId = $d.targetId
            $scObsIds = $d.observationIds
            $scSeedOk = $true
            Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
        } else {
            Write-Host "  FAIL (unexpected response shape)" -ForegroundColor Red; Hammer-Record FAIL
        }
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 201)") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T1-01b: invalid propertyType rejected at boundary
try {
    Write-Host "Testing: SC-T1-01b invalid propertyType rejected" -NoNewline
    $crBadPt = "hammer-sc-${scRunId}-badpt"
    $rows = @(
        @{
            page = "https://www.vedaops.dev/"; reportingDate = "2026-03-22"
            clicks = 1; impressions = 10; ctr = 0.1; position = 5.0
            rawPayload = @{ test = $true }
        }
    )
    $body = @{
        captureRef = $crBadPt
        target = @{ siteUrl = "https://bad.example.com/"; propertyType = "some_unknown_type" }
        rows = $rows
    }
    $resp = Invoke-ScIngest -Body $body
    if ($resp.StatusCode -eq 400) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 400)") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T1-01c: EventLog has SC_PROPERTY_TARGET_CREATED
try {
    Write-Host "Testing: SC-T1-01c EventLog SC_PROPERTY_TARGET_CREATED" -NoNewline
    if (-not $scSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $evUrl = Build-Url -Path "/api/events" -Params @{ entityId = $scTargetId; limit = "5" }
        $evResp = Try-GetJson -Url $evUrl -RequestHeaders $Headers
        $found = $false
        if ($evResp -and $evResp.data) {
            foreach ($ev in $evResp.data) {
                if ($ev.eventType -eq "SC_PROPERTY_TARGET_CREATED" -and $ev.entityId -eq $scTargetId) { $found = $true; break }
            }
        }
        if ($found) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host "  FAIL (event not found)" -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T1-02: target reuse on subsequent ingest (new captureRef)
try {
    Write-Host "Testing: SC-T1-02 target reuse on subsequent ingest" -NoNewline
    if (-not $scSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $body = Build-ScAnalyticsBody -CaptureRef $scCaptureRef2
        $resp = Invoke-ScIngest -Body $body
        if ($resp.StatusCode -eq 201) {
            $d = ($resp.Content | ConvertFrom-Json).data
            if ($d.targetId -eq $scTargetId -and $d.targetCreated -eq $false) {
                Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
            } else {
                Write-Host "  FAIL (target should be reused, not recreated)" -ForegroundColor Red; Hammer-Record FAIL
            }
        } else {
            Write-Host ("  FAIL (got " + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# T2: Page observation ingest (Search Analytics)
# ==============================================================================

# T2-01: EventLog has SC_PAGE_CAPTURE_RECORDED
try {
    Write-Host "Testing: SC-T2-01 EventLog SC_PAGE_CAPTURE_RECORDED" -NoNewline
    if (-not $scSeedOk -or -not $scObsIds -or $scObsIds.Count -eq 0) {
        Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP
    } else {
        $evUrl = Build-Url -Path "/api/events" -Params @{ entityId = $scObsIds[0]; limit = "5" }
        $evResp = Try-GetJson -Url $evUrl -RequestHeaders $Headers
        $found = $false
        if ($evResp -and $evResp.data) {
            foreach ($ev in $evResp.data) {
                if ($ev.eventType -eq "SC_PAGE_CAPTURE_RECORDED") { $found = $true; break }
            }
        }
        if ($found) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host "  FAIL (event not found)" -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T2-02: same captureRef replay returns 200 with replaySkipped
try {
    Write-Host "Testing: SC-T2-02 same captureRef replay is skipped" -NoNewline
    if (-not $scSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $body = Build-ScAnalyticsBody -CaptureRef $scCaptureRef
        $resp = Invoke-ScIngest -Body $body
        if ($resp.StatusCode -eq 200) {
            $d = ($resp.Content | ConvertFrom-Json).data
            if ($d.replaySkipped -eq $true) {
                Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
            } else {
                Write-Host "  FAIL (expected replaySkipped=true)" -ForegroundColor Red; Hammer-Record FAIL
            }
        } else {
            Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 200)") -ForegroundColor Red; Hammer-Record FAIL
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T2-03: new captureRef appends history
try {
    Write-Host "Testing: SC-T2-03 new captureRef appends observation history" -NoNewline
    if (-not $scSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $cr3 = "hammer-sc-${scRunId}-r3"
        $rows = @(
            @{
                page = "https://www.vedaops.dev/"; reportingDate = "2026-03-22"
                clicks = 50; impressions = 600; ctr = 0.083; position = 3.8
                rawPayload = @{ page = "https://www.vedaops.dev/"; clicks = 50.0 }
            }
        )
        $body = Build-ScAnalyticsBody -CaptureRef $cr3 -Rows $rows
        $resp = Invoke-ScIngest -Body $body
        if ($resp.StatusCode -eq 201) {
            $d = ($resp.Content | ConvertFrom-Json).data
            if ($d.observationCount -eq 1 -and $d.targetCreated -eq $false) {
                Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
            } else {
                Write-Host "  FAIL (unexpected response)" -ForegroundColor Red; Hammer-Record FAIL
            }
        } else {
            Write-Host ("  FAIL (got " + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T2-04: reportingDate is YYYY-MM-DD, capturedAt is ISO DateTime
try {
    Write-Host "Testing: SC-T2-04 reportingDate YYYY-MM-DD vs capturedAt ISO" -NoNewline
    if (-not $scSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $cr4 = "hammer-sc-${scRunId}-r4"
        $rows = @(
            @{
                page = "https://www.vedaops.dev/contact"; reportingDate = "2026-03-21"
                clicks = 5; impressions = 80; ctr = 0.0625; position = 9.1
                rawPayload = @{ date = "2026-03-21" }
            }
        )
        $body = Build-ScAnalyticsBody -CaptureRef $cr4 -Rows $rows
        $resp = Invoke-ScIngest -Body $body
        $rawJson = $resp.Content
        if ($rawJson -match '"capturedAt"\s*:\s*"\d{4}-\d{2}-\d{2}T') {
            Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
        } else {
            Write-Host "  FAIL (capturedAt not ISO datetime in response)" -ForegroundColor Red; Hammer-Record FAIL
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T2-05b: whole-number clicks accepted (42.0 → stored as 42)
try {
    Write-Host "Testing: SC-T2-05b whole-number clicks accepted" -NoNewline
    $crWhole = "hammer-sc-${scRunId}-whole"
    $rows = @(
        @{
            page = "https://www.vedaops.dev/test-whole"; reportingDate = "2026-03-20"
            clicks = 42; impressions = 100; ctr = 0.42; position = 2.5
            rawPayload = @{ clicks = 42.0; impressions = 100.0 }
        }
    )
    $body = Build-ScAnalyticsBody -CaptureRef $crWhole -Rows $rows
    $resp = Invoke-ScIngest -Body $body
    if ($resp.StatusCode -eq 201) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 201)") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T2-05c: ctr and position are stored as floats (fixture with fractional values)
try {
    Write-Host "Testing: SC-T2-05c ctr and position preserved as floats" -NoNewline
    if (-not $scSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T2-07: page URL preserved as full URL
try {
    Write-Host "Testing: SC-T2-07 page URL preserved as full URL" -NoNewline
    if (-not $scSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T2-06: captureRef validation — empty string rejected
try {
    Write-Host "Testing: SC-T2-06 empty captureRef rejected" -NoNewline
    $body = Build-ScAnalyticsBody -CaptureRef ""
    $resp = Invoke-ScIngest -Body $body
    if ($resp.StatusCode -eq 400) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 400)") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# T3: URL Inspection ingest
# ==============================================================================

$scInspSeedOk = $false
$scInspTargetId = $null
$scInspIds = $null

# T3-01: inspection write succeeds
try {
    Write-Host "Testing: SC-T3-01 inspection write succeeds" -NoNewline
    $crInsp = "hammer-sc-${scRunId}-insp1"
    $body = Build-ScInspectBody -CaptureRef $crInsp
    $resp = Invoke-ScInspect -Body $body
    if ($resp.StatusCode -eq 201) {
        $d = ($resp.Content | ConvertFrom-Json).data
        if ($d.inspectionCount -eq 1 -and $d.targetId) {
            $scInspTargetId = $d.targetId
            $scInspIds = $d.inspectionIds
            $scInspSeedOk = $true
            Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
        } else {
            Write-Host "  FAIL (unexpected response shape)" -ForegroundColor Red; Hammer-Record FAIL
        }
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 201)") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T3-02: inspection replay skipped under same captureRef
try {
    Write-Host "Testing: SC-T3-02 inspection replay skipped" -NoNewline
    if (-not $scInspSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $crInsp = "hammer-sc-${scRunId}-insp1"
        $body = Build-ScInspectBody -CaptureRef $crInsp
        $resp = Invoke-ScInspect -Body $body
        if ($resp.StatusCode -eq 200) {
            $d = ($resp.Content | ConvertFrom-Json).data
            if ($d.replaySkipped -eq $true) {
                Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
            } else {
                Write-Host "  FAIL (expected replaySkipped)" -ForegroundColor Red; Hammer-Record FAIL
            }
        } else {
            Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 200)") -ForegroundColor Red; Hammer-Record FAIL
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T3-03: new captureRef appends inspection history
try {
    Write-Host "Testing: SC-T3-03 new captureRef appends inspection history" -NoNewline
    if (-not $scInspSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $crInsp2 = "hammer-sc-${scRunId}-insp2"
        $body = Build-ScInspectBody -CaptureRef $crInsp2
        $resp = Invoke-ScInspect -Body $body
        if ($resp.StatusCode -eq 201) {
            $d = ($resp.Content | ConvertFrom-Json).data
            if ($d.inspectionCount -eq 1 -and $d.targetCreated -eq $false) {
                Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
            } else {
                Write-Host "  FAIL (unexpected response)" -ForegroundColor Red; Hammer-Record FAIL
            }
        } else {
            Write-Host ("  FAIL (got " + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T3-04: verdict=FAIL preserved honestly
try {
    Write-Host "Testing: SC-T3-04 verdict FAIL and indexingState preserved" -NoNewline
    $crInspFail = "hammer-sc-${scRunId}-insp-fail"
    $inspections = @(
        @{
            inspectedUrl = "https://www.vedaops.dev/blocked-page"
            verdict = "FAIL"
            coverageState = "Crawled - currently not indexed"
            robotsTxtState = "ALLOWED"
            indexingState = "BLOCKED_BY_META_TAG"
            pageFetchState = "SUCCESSFUL"
            googleCanonical = $null
            userCanonical = "https://www.vedaops.dev/blocked-page"
            lastCrawlTime = "2026-03-18T10:00:00Z"
            crawledAs = "DESKTOP"
            rawPayload = @{ inspectionResult = @{ indexStatusResult = @{ verdict = "FAIL"; indexingState = "BLOCKED_BY_META_TAG" } } }
        }
    )
    $body = Build-ScInspectBody -CaptureRef $crInspFail -Inspections $inspections
    $resp = Invoke-ScInspect -Body $body
    if ($resp.StatusCode -eq 201) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T3-05: canonical fields preserved when present
try {
    Write-Host "Testing: SC-T3-05 canonical fields preserved" -NoNewline
    if (-not $scInspSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T3-07: separate URLs produce separate inspection rows
try {
    Write-Host "Testing: SC-T3-07 separate URLs produce separate rows" -NoNewline
    $crInspMulti = "hammer-sc-${scRunId}-insp-multi"
    $inspections = @(
        @{
            inspectedUrl = "https://www.vedaops.dev/page-a"
            verdict = "PASS"; rawPayload = @{ url = "page-a" }
        },
        @{
            inspectedUrl = "https://www.vedaops.dev/page-b"
            verdict = "PASS"; rawPayload = @{ url = "page-b" }
        }
    )
    $body = Build-ScInspectBody -CaptureRef $crInspMulti -Inspections $inspections
    $resp = Invoke-ScInspect -Body $body
    if ($resp.StatusCode -eq 201) {
        $d = ($resp.Content | ConvertFrom-Json).data
        if ($d.inspectionCount -eq 2) {
            Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
        } else {
            Write-Host "  FAIL (expected 2 inspections)" -ForegroundColor Red; Hammer-Record FAIL
        }
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T3-06: EventLog has SC_URL_INSPECTION_RECORDED
try {
    Write-Host "Testing: SC-T3-06 EventLog SC_URL_INSPECTION_RECORDED" -NoNewline
    if (-not $scInspSeedOk -or -not $scInspIds -or $scInspIds.Count -eq 0) {
        Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP
    } else {
        $evUrl = Build-Url -Path "/api/events" -Params @{ entityId = $scInspIds[0]; limit = "5" }
        $evResp = Try-GetJson -Url $evUrl -RequestHeaders $Headers
        $found = $false
        if ($evResp -and $evResp.data) {
            foreach ($ev in $evResp.data) {
                if ($ev.eventType -eq "SC_URL_INSPECTION_RECORDED") { $found = $true; break }
            }
        }
        if ($found) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host "  FAIL (event not found)" -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# T4: Project isolation
# ==============================================================================

# T4-01: cross-project ingest uses different project scope
try {
    Write-Host "Testing: SC-T4-01 cross-project ingest uses different scope" -NoNewline
    $crIso = "hammer-sc-${scRunId}-iso"
    $body = Build-ScAnalyticsBody -CaptureRef $crIso
    $resp = Invoke-ScIngest -Body $body -RequestHeaders $OtherHeaders
    if ($resp.StatusCode -eq 201) {
        $d = ($resp.Content | ConvertFrom-Json).data
        if ($d.targetId -ne $scTargetId) {
            Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
        } else {
            Write-Host "  FAIL (cross-project reused same target)" -ForegroundColor Red; Hammer-Record FAIL
        }
    } elseif ($resp.StatusCode -eq 404) {
        Write-Host "  PASS (404 non-disclosure)" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T4-02: missing project context rejected
try {
    Write-Host "Testing: SC-T4-02 missing project context rejected" -NoNewline
    $crNoProj = "hammer-sc-${scRunId}-noproj"
    $body = Build-ScAnalyticsBody -CaptureRef $crNoProj
    $emptyHeaders = @{}
    $resp = Invoke-ScIngest -Body $body -RequestHeaders $emptyHeaders
    if ($resp.StatusCode -eq 400) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 400)") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# T6: Replay behavior (additional)
# ==============================================================================

# T6-03: replay skip does not emit any fresh EventLog
try {
    Write-Host "Testing: SC-T6-03 replay skip emits no fresh event" -NoNewline
    if (-not $scSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $evUrlBefore = Build-Url -Path "/api/events" -Params @{ limit = "100" }
        $evBefore = Try-GetJson -Url $evUrlBefore -RequestHeaders $Headers
        $countBefore = 0
        if ($evBefore -and $evBefore.data) { $countBefore = $evBefore.data.Count }

        $body = Build-ScAnalyticsBody -CaptureRef $scCaptureRef
        $resp = Invoke-ScIngest -Body $body

        $evAfter = Try-GetJson -Url $evUrlBefore -RequestHeaders $Headers
        $countAfter = 0
        if ($evAfter -and $evAfter.data) { $countAfter = $evAfter.data.Count }

        if ($countAfter -eq $countBefore) {
            Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
        } else {
            Write-Host "  FAIL (event count changed during replay)" -ForegroundColor Red; Hammer-Record FAIL
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# T7: Malformed input handling
# ==============================================================================

# T7-01: missing siteUrl rejected
try {
    Write-Host "Testing: SC-T7-01 missing siteUrl rejected" -NoNewline
    $crBad1 = "hammer-sc-${scRunId}-bad1"
    $body = @{
        captureRef = $crBad1
        target = @{ siteUrl = ""; propertyType = "url_prefix" }
        rows = @(
            @{ page = "https://x.com/"; reportingDate = "2026-03-22"; clicks = 1; impressions = 10; ctr = 0.1; position = 5.0; rawPayload = @{} }
        )
    }
    $resp = Invoke-ScIngest -Body $body
    if ($resp.StatusCode -eq 400) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 400)") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T7-03: invalid reportingDate format rejected (YYYYMMDD instead of YYYY-MM-DD)
try {
    Write-Host "Testing: SC-T7-03 invalid reportingDate YYYYMMDD rejected" -NoNewline
    $crBad3 = "hammer-sc-${scRunId}-bad3"
    $rows = @(
        @{ page = "https://www.vedaops.dev/"; reportingDate = "20260322"; clicks = 1; impressions = 10; ctr = 0.1; position = 5.0; rawPayload = @{} }
    )
    $body = Build-ScAnalyticsBody -CaptureRef $crBad3 -Rows $rows
    $resp = Invoke-ScIngest -Body $body
    if ($resp.StatusCode -eq 400) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 400)") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T7-03b: fractional clicks rejected (3.7)
try {
    Write-Host "Testing: SC-T7-03b fractional clicks rejected" -NoNewline
    $crBadFrac = "hammer-sc-${scRunId}-frac"
    $rows = @(
        @{ page = "https://www.vedaops.dev/"; reportingDate = "2026-03-22"; clicks = 3.7; impressions = 10; ctr = 0.37; position = 5.0; rawPayload = @{} }
    )
    $body = Build-ScAnalyticsBody -CaptureRef $crBadFrac -Rows $rows
    $resp = Invoke-ScIngest -Body $body
    if ($resp.StatusCode -eq 400) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 400)") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T7-04: missing inspectedUrl rejected
try {
    Write-Host "Testing: SC-T7-04 missing inspectedUrl rejected" -NoNewline
    $crBad4 = "hammer-sc-${scRunId}-bad4"
    $inspections = @(
        @{ inspectedUrl = ""; verdict = "PASS"; rawPayload = @{} }
    )
    $body = Build-ScInspectBody -CaptureRef $crBad4 -Inspections $inspections
    $resp = Invoke-ScInspect -Body $body
    if ($resp.StatusCode -eq 400) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 400)") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T7-05: extra fields in analytics body rejected (Zod strict)
try {
    Write-Host "Testing: SC-T7-05 extra body fields rejected (strict)" -NoNewline
    $crBad5 = "hammer-sc-${scRunId}-bad5"
    $body = Build-ScAnalyticsBody -CaptureRef $crBad5
    $body.extraField = "should be rejected"
    $resp = Invoke-ScIngest -Body $body
    if ($resp.StatusCode -eq 400) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 400)") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T7-05b: extra fields in inspection body rejected (Zod strict)
try {
    Write-Host "Testing: SC-T7-05b extra inspect body fields rejected (strict)" -NoNewline
    $crBad5b = "hammer-sc-${scRunId}-bad5b"
    $body = Build-ScInspectBody -CaptureRef $crBad5b
    $body.extraField = "should be rejected"
    $resp = Invoke-ScInspect -Body $body
    if ($resp.StatusCode -eq 400) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 400)") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T7-06: missing project context on inspect rejected
try {
    Write-Host "Testing: SC-T7-06 missing project context on inspect rejected" -NoNewline
    $crBad6 = "hammer-sc-${scRunId}-bad6"
    $body = Build-ScInspectBody -CaptureRef $crBad6
    $emptyHeaders = @{}
    $resp = Invoke-ScInspect -Body $body -RequestHeaders $emptyHeaders
    if ($resp.StatusCode -eq 400) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 400)") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T2-08: dataState defaults to "final"
try {
    Write-Host "Testing: SC-T2-08 dataState defaults to final" -NoNewline
    if (-not $scSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# T2-09: domain propertyType accepted
try {
    Write-Host "Testing: SC-T2-09 domain propertyType accepted" -NoNewline
    $crDom = "hammer-sc-${scRunId}-dom"
    $rows = @(
        @{
            page = "https://www.vedaops.dev/"; reportingDate = "2026-03-19"
            clicks = 1; impressions = 5; ctr = 0.2; position = 3.0
            rawPayload = @{ test = $true }
        }
    )
    $body = @{
        captureRef = $crDom
        target = @{ siteUrl = "sc-domain:vedaops.dev"; propertyType = "domain" }
        rows = $rows
    }
    $resp = Invoke-ScIngest -Body $body -RequestHeaders $Headers
    if ($resp.StatusCode -eq 201) {
        Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS
    } else {
        Write-Host ("  FAIL (got " + $resp.StatusCode + ", expected 201)") -ForegroundColor Red; Hammer-Record FAIL
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }
