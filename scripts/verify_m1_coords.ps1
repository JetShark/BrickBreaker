# Verifies Milestone 1 logical <-> local LUF coordinate math and 16:9 orthographic frustum fit.
# Mirrors constants and formulas from Content/Verse/board_coords.verse.

$ErrorActionPreference = 'Stop'

$BoardWidth = 800.0
$BoardHeight = 900.0
$BoardHalfWidth = 400.0
$BoardHalfHeight = 450.0
$CmPerUnit = 1.0
$VerticalMarginUnits = 30.0
$Tolerance = 0.01

function Convert-LogicalToLocal([double]$x, [double]$y, [double]$depthCm = 0.0) {
    return [pscustomobject]@{
        Left    = ($BoardHalfWidth - $x) * $CmPerUnit
        Up      = ($BoardHalfHeight - $y) * $CmPerUnit
        Forward = $depthCm
    }
}

function Convert-LocalToLogical($vec) {
    return [pscustomobject]@{
        X = $BoardHalfWidth - ($vec.Left / $CmPerUnit)
        Y = $BoardHalfHeight - ($vec.Up / $CmPerUnit)
    }
}

$failed = $false

Write-Host "=== 1. Corner & Anchor Round-Trip Checks (tol < $Tolerance) ==="
$points = @(
    @{ Name = 'TopLeft (0,0)';        X = 0.0;   Y = 0.0 },
    @{ Name = 'TopRight (800,0)';     X = 800.0; Y = 0.0 },
    @{ Name = 'BottomLeft (0,900)';   X = 0.0;   Y = 900.0 },
    @{ Name = 'BottomRight (800,900)';X = 800.0; Y = 900.0 },
    @{ Name = 'Paddle (400,820)';     X = 400.0; Y = 820.0 }
)

foreach ($pt in $points) {
    $local = Convert-LogicalToLocal $pt.X $pt.Y 0.0
    $back  = Convert-LocalToLogical $local
    $dx = [Math]::Abs($back.X - $pt.X)
    $dy = [Math]::Abs($back.Y - $pt.Y)
    $ok = ($dx -lt $Tolerance) -and ($dy -lt $Tolerance)
    if (-not $ok) { $failed = $true }
    $status = if ($ok) { 'PASS' } else { 'FAIL' }
    Write-Host ("[{0}] {1,-22} -> LUF=({2,6:F1}, {3,6:F1}, {4,4:F1}) -> back=({5,6:F2}, {6,6:F2}) err=({7:F4}, {8:F4})" -f `
        $status, $pt.Name, $local.Left, $local.Up, $local.Forward, $back.X, $back.Y, $dx, $dy)
}

Write-Host "`n=== 2. Brick Grid Proportion Check ==="
$gridTop = 56.0
$gridHeight = 500.0
$gridBottomPct = (($gridTop + $gridHeight) / $BoardHeight) * 100.0
$gridOk = ($gridBottomPct -ge 55.0) -and ($gridBottomPct -le 65.0)
if (-not $gridOk) { $failed = $true }
Write-Host ("[{0}] Brick grid bottom y={1:F1} ({2:F1}% of 900 height); paddle at y=820 ({3:F1}%)" -f `
    ($(if ($gridOk) { 'PASS' } else { 'FAIL' })), ($gridTop + $gridHeight), $gridBottomPct, ((820.0 / 900.0) * 100.0))

Write-Host "`n=== 3. Orthographic Frustum Fit at 16:9 (1280x720 & 1920x1080) ==="
$totalH = $BoardHeight + ($VerticalMarginUnits * 2.0)
$orthoW = $totalH * (16.0 / 9.0) * $CmPerUnit
$boardWidthPct = ($BoardWidth / $orthoW) * 100.0
$sidebarPct = (100.0 - $boardWidthPct) / 2.0
$naiveWidth64 = $BoardWidth / 0.64
$naiveHeight64 = $naiveWidth64 * (9.0 / 16.0)

foreach ($res in @(@{ W = 1280; H = 720 }, @{ W = 1920; H = 1080 })) {
    $aspect = $res.W / $res.H
    $visH = $orthoW / $aspect
    $fitsH = $visH -ge ($BoardHeight + ($VerticalMarginUnits * 2.0) - 0.01)
    $fitsW = $orthoW -ge $BoardWidth
    $ok = $fitsH -and $fitsW
    if (-not $ok) { $failed = $true }
    Write-Host ("[{0}] {1}x{2} (aspect {3:F4}): OrthoW={4:F2} cm, VisH={5:F2} cm, Board={6:F1}% width, Sidebars={7:F1}% each" -f `
        ($(if ($ok) { 'PASS' } else { 'FAIL' })), $res.W, $res.H, $aspect, $orthoW, $visH, $boardWidthPct, $sidebarPct)
}
Write-Host ("       (Reference: naive 64% width gives OrthoW={0:F1} cm, VisH={1:F1} cm -> CLIPS 900-unit board!)" -f $naiveWidth64, $naiveHeight64)

Write-Host "`n=== 4. Slot Isolation Check (100 m spacing) ==="
$slotSpacingCm = 10000.0
$minGapCm = $slotSpacingCm - $orthoW
$isoOk = $minGapCm -gt 0.0
if (-not $isoOk) { $failed = $true }
Write-Host ("[{0}] Slot spacing={1:F0} cm, OrthoW={2:F2} cm, clear gap={3:F2} cm between adjacent camera frustums" -f `
    ($(if ($isoOk) { 'PASS' } else { 'FAIL' })), $slotSpacingCm, $orthoW, $minGapCm)

if ($failed) {
    exit 1
}
Write-Host "`nAll Milestone 1 math checks PASSED."
