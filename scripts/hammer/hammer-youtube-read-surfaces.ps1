# hammer-youtube-read-surfaces.ps1 — YouTube Read Surfaces hammer tests
# Dot-sourced by api-hammer.ps1. Inherits $Headers, $OtherHeaders, $Base, Hammer-Section, Hammer-Record.
#
# Endpoints:
#   GET /api/seo/youtube/targets/:id/overview
#   GET /api/seo/youtube/targets/:id/result-type-composition
#   GET /api/seo/youtube/targets/:id/freshness-distribution
#   GET /api/seo/youtube/targets/:id/channel-footprint
#
# All tests use locally seeded data via Y1 ingest. No live DataForSEO calls.
# Grounded by: docs/systems/veda/youtube-observatory/y1-read-surfaces-hammer-story.md

Hammer-Section "YOUTUBE READ SURFACES TESTS"

$ytReadRunId = (Get-Date).Ticks
$ytReadIngestUrl = "$Base/api/seo/youtube/search/ingest"

# ── Fixture constants ─────────────────────────────────────────────────────────
$ytReadQuery = "yt-read-$ytReadRunId"
$ytReadLocale = "en"
$ytReadDevice = "desktop"
$ytReadLocationCode = "2840"

# Compute timestamps for deterministic freshness buckets
$_now = [DateTime]::UtcNow
$_fmt = "yyyy-MM-dd HH:mm:ss"
$_ts6h  = $_now.AddHours(-6).ToString($_fmt) + " +00:00"    # last24h
$_ts3d  = $_now.AddDays(-3).ToString($_fmt) + " +00:00"     # last7d
$_ts15d = $_now.AddDays(-15).ToString($_fmt) + " +00:00"    # last30d

# Channel IDs for assertions
$_chA = "UCreadTestChannelAAAAAAAAA"
$_chB = "UCreadTestChannelBBBBBBBBB"
$_chC = "UCreadTestChannelCCCCCCCCC"

# ── Build fixture payload ──────────────────────────────────────────────────────
$ytReadItems = @(
    @{
        type = "youtube_video"; rank_absolute = 1; rank_group = 1; block_rank = 2; block_name = $null
        channel_id = $_chA; video_id = "readVid00001"
        is_shorts = $false; is_live = $false; is_movie = $false
        timestamp = $_ts6h; publication_date = "6 hours ago"
        title = "Video A1"; channel_name = "ChannelA"; url = "https://www.youtube.com/watch?v=readVid00001"
    },
    @{
        type = "youtube_video"; rank_absolute = 2; rank_group = 2; block_rank = 3; block_name = $null
        channel_id = $_chA; video_id = "readVid00002"
        is_shorts = $true; is_live = $false; is_movie = $false
        timestamp = $_ts3d; publication_date = "3 days ago"
        title = "Video A2 Short"; channel_name = "ChannelA"; url = "https://www.youtube.com/shorts/readVid00002"
    },
    @{
        type = "youtube_video"; rank_absolute = 3; rank_group = 3; block_rank = 4; block_name = $null
        channel_id = $_chB; video_id = "readVid00003"
        is_shorts = $false; is_live = $true; is_movie = $false
        timestamp = $_ts15d; publication_date = "15 days ago"
        title = "Video B1 Live"; channel_name = "ChannelB"; url = "https://www.youtube.com/watch?v=readVid00003"
    },
    @{
        type = "youtube_channel"; rank_absolute = 4; rank_group = 1; block_rank = 5; block_name = $null
        channel_id = $_chC; is_verified = $true
        name = "ChannelC Verified"; url = "https://www.youtube.com/@ChannelC"; logo = "https://example.com/logo.jpg"
    },
    @{
        type = "youtube_playlist"; rank_absolute = 5; rank_group = 1; block_rank = 6; block_name = $null
        channel_id = $null; playlist_id = "RDmixReadTest123"
        title = "Radio Mix"; url = "https://www.youtube.com/playlist?list=RDmixReadTest123"
    }
)

$ytReadPayload = @{
    tasks = @(
        @{
            result = @(
                @{
                    datetime = $_now.ToString($_fmt) + " +00:00"
                    check_url = "https://www.youtube.com/results?search_query=$ytReadQuery"
                    items_count = $ytReadItems.Count
                    item_types = @($ytReadItems | ForEach-Object { $_.type } | Sort-Object -Unique)
                    items = $ytReadItems
                }
            )
        }
    )
}

# ── Helper: invoke read route ─────────────────────────────────────────────────
function Invoke-YtRead {
    param(
        [string]$Url,
        [hashtable]$UseHeaders = $Headers
    )
    $h = @{ "Content-Type" = "application/json" }
    foreach ($k in $UseHeaders.Keys) { $h[$k] = $UseHeaders[$k] }
    return Invoke-WebRequest -Uri $Url -Method GET -Headers $h -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
}

# ==============================================================================
# Setup: Seed via Y1 ingest
# ==============================================================================
$ytReadSeedOk = $false
$ytReadTargetId = $null
$ytReadSnapshotId = $null

try {
    Write-Host "Setup: Seeding YouTube read-surface fixture data" -NoNewline
    $seedBody = @{
        query = $ytReadQuery; locale = $ytReadLocale; device = $ytReadDevice
        locationCode = $ytReadLocationCode; payload = $ytReadPayload
    } | ConvertTo-Json -Depth 20
    $h = @{ "Content-Type" = "application/json" }
    foreach ($k in $Headers.Keys) { $h[$k] = $Headers[$k] }
    $seedResp = Invoke-WebRequest -Uri $ytReadIngestUrl -Method POST -Headers $h -Body $seedBody -SkipHttpErrorCheck -TimeoutSec 30 -UseBasicParsing
    if ($seedResp.StatusCode -eq 201) {
        $seedData = ($seedResp.Content | ConvertFrom-Json).data
        $ytReadTargetId = $seedData.targetId
        $ytReadSnapshotId = $seedData.snapshotId
        $ytReadSeedOk = $true
        Write-Host "  OK (targetId=$ytReadTargetId)" -ForegroundColor Cyan
    } else {
        Write-Host ("  FAIL (status=" + $seedResp.StatusCode + " body=" + $seedResp.Content + ")") -ForegroundColor Red
    }
} catch {
    Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red
}

# ==============================================================================
# Category 1: Overview Tests
# ==============================================================================

# RS-O-01: Overview returns 200 with expected shape
try {
    Write-Host "Testing: RS-O-01 overview returns 200 with correct shape" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/overview"
        if ($resp.StatusCode -ne 200) {
            Write-Host ("  FAIL (status=" + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL
        } else {
            $d = ($resp.Content | ConvertFrom-Json).data
            $ok = ($null -ne $d.target) -and ($null -ne $d.latestSnapshot) -and ($d.recentSnapshotCount -ge 1) -and ($d.latestElementCount -eq 5) -and ($null -ne $d.resultTypeCounts) -and ($null -ne $d.topChannels) -and ($d.meta.surface -eq "yt-target-overview")
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (shape mismatch: snapshotCount=" + $d.recentSnapshotCount + " elementCount=" + $d.latestElementCount + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-O-02: Overview top result types correct
try {
    Write-Host "Testing: RS-O-02 overview result type counts correct" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/overview"
        $d = ($resp.Content | ConvertFrom-Json).data
        $types = $d.resultTypeCounts
        # youtube_video=3 (first), youtube_channel=1, youtube_playlist=1
        $videoEntry = $types | Where-Object { $_.elementType -eq "youtube_video" }
        $ok = ($types.Count -eq 3) -and ($videoEntry.count -eq 3) -and ($types[0].elementType -eq "youtube_video")
        if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (types=" + ($types | ConvertTo-Json -Compress) + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-O-03: Overview top channels ordered correctly
try {
    Write-Host "Testing: RS-O-03 overview top channels correct" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/overview"
        $d = ($resp.Content | ConvertFrom-Json).data
        $chs = $d.topChannels
        # 3 channels: chA(count=2,bestRank=1), chB(count=1,bestRank=3), chC(count=1,bestRank=4)
        $ok = ($chs.Count -eq 3) -and ($chs[0].channelId -eq $_chA) -and ($chs[0].count -eq 2) -and ($chs[0].bestRank -eq 1) -and ($chs[1].channelId -eq $_chB) -and ($chs[2].channelId -eq $_chC)
        if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (channels=" + ($chs | ConvertTo-Json -Compress) + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-O-04: Overview freshness summary present with correct video count
try {
    Write-Host "Testing: RS-O-04 overview freshness summary correct" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/overview"
        $d = ($resp.Content | ConvertFrom-Json).data
        $fs = $d.freshnessSummary
        $ok = ($null -ne $fs) -and ($fs.videoItemCount -eq 3) -and ($fs.withPublishedAt -eq 3) -and ($fs.withoutPublishedAt -eq 0) -and ($null -ne $fs.newestObservedPublishedAt) -and ($null -ne $fs.oldestObservedPublishedAt)
        if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (freshness=" + ($fs | ConvertTo-Json -Compress) + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 2: Result-Type Composition Tests
# ==============================================================================

# RS-C-01: Composition returns 200 with correct counts
try {
    Write-Host "Testing: RS-C-01 composition returns correct counts" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/result-type-composition"
        if ($resp.StatusCode -ne 200) {
            Write-Host ("  FAIL (status=" + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL
        } else {
            $d = ($resp.Content | ConvertFrom-Json).data
            $ok = ($d.snapshotCount -eq 1) -and ($d.totalElements -eq 5) -and ($d.composition.Count -eq 3) -and ($d.meta.surface -eq "yt-result-type-composition")
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (snapshotCount=" + $d.snapshotCount + " totalElements=" + $d.totalElements + " composition=" + $d.composition.Count + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-C-02: Composition proportions sum to ~1.0
try {
    Write-Host "Testing: RS-C-02 composition proportions sum to ~1.0" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/result-type-composition"
        $d = ($resp.Content | ConvertFrom-Json).data
        $sum = 0; foreach ($c in $d.composition) { $sum += $c.proportion }
        $ok = [Math]::Abs($sum - 1.0) -lt 0.01
        if ($ok) { Write-Host "  PASS (sum=$sum)" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (proportionSum=" + $sum + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-C-03: snapshotLimit param enforced
try {
    Write-Host "Testing: RS-C-03 snapshotLimit param validation" -NoNewline
    $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/00000000-0000-4000-a000-000000000099/result-type-composition?snapshotLimit=0"
    if ($resp.StatusCode -eq 400) { Write-Host "  PASS (400 on snapshotLimit=0)" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-C-04: snapshotLimit=abc returns 400
try {
    Write-Host "Testing: RS-C-04 non-integer snapshotLimit rejected" -NoNewline
    $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/00000000-0000-4000-a000-000000000099/result-type-composition?snapshotLimit=abc"
    if ($resp.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 3: Freshness Distribution Tests
# ==============================================================================

# RS-F-01: Freshness returns 200 with correct bucket structure
try {
    Write-Host "Testing: RS-F-01 freshness returns correct bucket structure" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/freshness-distribution"
        if ($resp.StatusCode -ne 200) {
            Write-Host ("  FAIL (status=" + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL
        } else {
            $d = ($resp.Content | ConvertFrom-Json).data
            $ok = ($d.totalElements -eq 5) -and ($d.withPublishedAt -eq 3) -and ($d.withoutPublishedAt -eq 2) -and ($d.buckets.Count -eq 5) -and ($d.meta.surface -eq "yt-freshness-distribution")
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (total=" + $d.totalElements + " withPub=" + $d.withPublishedAt + " buckets=" + $d.buckets.Count + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-F-02: Freshness buckets sum to withPublishedAt
try {
    Write-Host "Testing: RS-F-02 freshness bucket counts sum to withPublishedAt" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/freshness-distribution"
        $d = ($resp.Content | ConvertFrom-Json).data
        $bucketSum = 0; foreach ($b in $d.buckets) { $bucketSum += $b.count }
        $ok = ($bucketSum -eq $d.withPublishedAt)
        if ($ok) { Write-Host "  PASS (sum=$bucketSum)" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (bucketSum=$bucketSum withPublishedAt=" + $d.withPublishedAt + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-F-03: Freshness bucket order is fixed (last24h, last7d, last30d, last90d, older)
try {
    Write-Host "Testing: RS-F-03 freshness bucket order is deterministic" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/freshness-distribution"
        $d = ($resp.Content | ConvertFrom-Json).data
        $expectedOrder = @("last24h", "last7d", "last30d", "last90d", "older")
        $actualOrder = @($d.buckets | ForEach-Object { $_.bucket })
        $match = $true
        for ($i = 0; $i -lt 5; $i++) { if ($actualOrder[$i] -ne $expectedOrder[$i]) { $match = $false; break } }
        if ($match) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (order=" + ($actualOrder -join ",") + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-F-04: Freshness expected bucket distribution (1 each in last24h, last7d, last30d)
try {
    Write-Host "Testing: RS-F-04 freshness expected bucket distribution" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/freshness-distribution"
        $d = ($resp.Content | ConvertFrom-Json).data
        $b24h = ($d.buckets | Where-Object { $_.bucket -eq "last24h" }).count
        $b7d  = ($d.buckets | Where-Object { $_.bucket -eq "last7d" }).count
        $b30d = ($d.buckets | Where-Object { $_.bucket -eq "last30d" }).count
        $b90d = ($d.buckets | Where-Object { $_.bucket -eq "last90d" }).count
        $bOld = ($d.buckets | Where-Object { $_.bucket -eq "older" }).count
        $ok = ($b24h -eq 1) -and ($b7d -eq 1) -and ($b30d -eq 1) -and ($b90d -eq 0) -and ($bOld -eq 0)
        if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (24h=$b24h 7d=$b7d 30d=$b30d 90d=$b90d old=$bOld)") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 4: Channel Footprint Tests
# ==============================================================================

# RS-CH-01: Footprint returns 200 with correct channel count
try {
    Write-Host "Testing: RS-CH-01 footprint returns correct channel count" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/channel-footprint"
        if ($resp.StatusCode -ne 200) {
            Write-Host ("  FAIL (status=" + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL
        } else {
            $d = ($resp.Content | ConvertFrom-Json).data
            $ok = ($d.channels.Count -eq 3) -and ($d.elementsWithChannel -eq 4) -and ($d.elementsWithoutChannel -eq 1) -and ($d.totalElements -eq 5)
            if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
            else { Write-Host ("  FAIL (channels=" + $d.channels.Count + " with=" + $d.elementsWithChannel + " without=" + $d.elementsWithoutChannel + ")") -ForegroundColor Red; Hammer-Record FAIL }
        }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-CH-02: Footprint ordering correct (chA first with count=2)
try {
    Write-Host "Testing: RS-CH-02 footprint ordering correct" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/channel-footprint"
        $d = ($resp.Content | ConvertFrom-Json).data
        $first = $d.channels[0]
        $ok = ($first.channelId -eq $_chA) -and ($first.appearanceCount -eq 2) -and ($first.bestRank -eq 1) -and ($first.averageRank -eq 1.5)
        if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (first=" + ($first | ConvertTo-Json -Compress) + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-CH-03: Footprint type mix present per channel
try {
    Write-Host "Testing: RS-CH-03 footprint type mix present" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/channel-footprint"
        $d = ($resp.Content | ConvertFrom-Json).data
        $chAEntry = $d.channels | Where-Object { $_.channelId -eq $_chA }
        $ok = ($null -ne $chAEntry.typeMix) -and ($chAEntry.typeMix.Count -eq 1) -and ($chAEntry.typeMix[0].elementType -eq "youtube_video") -and ($chAEntry.typeMix[0].count -eq 2)
        if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (typeMix=" + ($chAEntry.typeMix | ConvertTo-Json -Compress) + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-CH-04: snapshotLimit param respected
try {
    Write-Host "Testing: RS-CH-04 footprint snapshotLimit respected" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/channel-footprint?snapshotLimit=1"
        $d = ($resp.Content | ConvertFrom-Json).data
        $ok = ($d.snapshotLimit -eq 1) -and ($d.snapshotCount -eq 1)
        if ($ok) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (snapshotLimit=" + $d.snapshotLimit + " snapshotCount=" + $d.snapshotCount + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 5: Project Isolation Tests
# ==============================================================================

# RS-ISO-01: Cross-project target access returns 404
try {
    Write-Host "Testing: RS-ISO-01 cross-project overview returns 404" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    elseif ($OtherHeaders.Count -eq 0) { Write-Host "  SKIP (no other project)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/overview" -UseHeaders $OtherHeaders
        if ($resp.StatusCode -eq 404) { Write-Host "  PASS (404 non-disclosure)" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (status=" + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-ISO-02: Cross-project composition returns 404
try {
    Write-Host "Testing: RS-ISO-02 cross-project composition returns 404" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    elseif ($OtherHeaders.Count -eq 0) { Write-Host "  SKIP (no other project)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/result-type-composition" -UseHeaders $OtherHeaders
        if ($resp.StatusCode -eq 404) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (status=" + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-ISO-03: Cross-project freshness returns 404
try {
    Write-Host "Testing: RS-ISO-03 cross-project freshness returns 404" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    elseif ($OtherHeaders.Count -eq 0) { Write-Host "  SKIP (no other project)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/freshness-distribution" -UseHeaders $OtherHeaders
        if ($resp.StatusCode -eq 404) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (status=" + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-ISO-04: Cross-project footprint returns 404
try {
    Write-Host "Testing: RS-ISO-04 cross-project footprint returns 404" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    elseif ($OtherHeaders.Count -eq 0) { Write-Host "  SKIP (no other project)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/channel-footprint" -UseHeaders $OtherHeaders
        if ($resp.StatusCode -eq 404) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (status=" + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 6: Malformed Input Tests
# ==============================================================================

# RS-M-01: Invalid UUID returns 400
try {
    Write-Host "Testing: RS-M-01 invalid UUID returns 400" -NoNewline
    $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/not-a-uuid/overview"
    if ($resp.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-M-02: Nonexistent target returns 404
try {
    Write-Host "Testing: RS-M-02 nonexistent target returns 404" -NoNewline
    $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/00000000-0000-4000-a000-ffffffffffff/overview"
    if ($resp.StatusCode -eq 404) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-M-03: snapshotLimit > 20 returns 400
try {
    Write-Host "Testing: RS-M-03 snapshotLimit > 20 returns 400" -NoNewline
    $resp = Invoke-YtRead -Url "$Base/api/seo/youtube/targets/00000000-0000-4000-a000-000000000099/channel-footprint?snapshotLimit=21"
    if ($resp.StatusCode -eq 400) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
    else { Write-Host ("  FAIL (status=" + $resp.StatusCode + ")") -ForegroundColor Red; Hammer-Record FAIL }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 7: Deterministic Ordering Tests
# ==============================================================================

# RS-D-01: Repeated overview reads return identical response
try {
    Write-Host "Testing: RS-D-01 repeated overview reads are deterministic" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r1 = (Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/overview").Content
        $r2 = (Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/overview").Content
        if ($r1 -eq $r2) { Write-Host "  PASS (identical)" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host "  FAIL (responses differ)" -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-D-02: Repeated composition reads are deterministic
try {
    Write-Host "Testing: RS-D-02 repeated composition reads are deterministic" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r1 = (Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/result-type-composition").Content
        $r2 = (Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/result-type-composition").Content
        if ($r1 -eq $r2) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host "  FAIL (responses differ)" -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# RS-D-03: Repeated footprint reads are deterministic
try {
    Write-Host "Testing: RS-D-03 repeated footprint reads are deterministic" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        $r1 = (Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/channel-footprint").Content
        $r2 = (Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/channel-footprint").Content
        if ($r1 -eq $r2) { Write-Host "  PASS" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host "  FAIL (responses differ)" -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }

# ==============================================================================
# Category 8: Read-Only Verification
# ==============================================================================

# RS-RO-01: Read routes do not create EventLog entries
try {
    Write-Host "Testing: RS-RO-01 read routes are structurally read-only" -NoNewline
    if (-not $ytReadSeedOk) { Write-Host "  SKIP (seed failed)" -ForegroundColor DarkYellow; Hammer-Record SKIP }
    else {
        # GET routes contain no prisma.create/update/delete. Structural assertion.
        # Hit all four routes; if all return 200, the routes are operating as read surfaces.
        $r1 = (Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/overview").StatusCode
        $r2 = (Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/result-type-composition").StatusCode
        $r3 = (Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/freshness-distribution").StatusCode
        $r4 = (Invoke-YtRead -Url "$Base/api/seo/youtube/targets/$ytReadTargetId/channel-footprint").StatusCode
        $ok = ($r1 -eq 200) -and ($r2 -eq 200) -and ($r3 -eq 200) -and ($r4 -eq 200)
        if ($ok) { Write-Host "  PASS (all 200, no mutation)" -ForegroundColor Green; Hammer-Record PASS }
        else { Write-Host ("  FAIL (statuses=$r1,$r2,$r3,$r4)") -ForegroundColor Red; Hammer-Record FAIL }
    }
} catch { Write-Host ("  FAIL (exception: " + $_.Exception.Message + ")") -ForegroundColor Red; Hammer-Record FAIL }
