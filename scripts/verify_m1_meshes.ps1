# Validates Milestone 1 OBJ/MTL base meshes in SourceArt/Meshes/.
# Checks bounds, centered pivot, winding/normals, UVs, material slots, and manifold integrity.

$ErrorActionPreference = 'Stop'
$MeshDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'SourceArt\Meshes'
$failed = $false

function Test-ObjMesh([string]$name, [double]$expX, [double]$expY, [double]$expZ, [bool]$expectClosed, [string[]]$expectMats, [bool]$checkFrontMinusX) {
    $objPath = Join-Path $MeshDir "$name.obj"
    $mtlPath = Join-Path $MeshDir "$name.mtl"
    if (-not (Test-Path $objPath)) { Write-Host "[FAIL] Missing $objPath"; $script:failed = $true; return }
    if (-not (Test-Path $mtlPath)) { Write-Host "[FAIL] Missing $mtlPath"; $script:failed = $true; return }

    $mtlMats = @{}
    foreach ($line in Get-Content $mtlPath) {
        if ($line -match '^newmtl\s+(\S+)') { $mtlMats[$Matches[1]] = $true }
    }

    $verts = [System.Collections.Generic.List[object]]::new()
    $uvs   = [System.Collections.Generic.List[object]]::new()
    $norms = [System.Collections.Generic.List[object]]::new()
    $usedMats = @{}
    $edgeCounts = @{}
    $triCount = 0
    $degenCount = 0
    $badNormCount = 0
    $windingErr = 0
    $badIdx = 0
    $uvOut = 0
    $frontNormOk = $true
    $curMat = ''

    foreach ($raw in Get-Content $objPath) {
        $line = $raw.Trim()
        if ($line -eq '' -or $line.StartsWith('#')) { continue }
        $parts = $line -split '\s+'
        switch ($parts[0]) {
            'v'  { $verts.Add(@([double]$parts[1], [double]$parts[2], [double]$parts[3])) }
            'vt' {
                $u = [double]$parts[1]; $v = [double]$parts[2]
                if ($u -lt -0.0001 -or $u -gt 1.0001 -or $v -lt -0.0001 -or $v -gt 1.0001) { $uvOut++ }
                $uvs.Add(@($u, $v))
            }
            'vn' {
                $nx = [double]$parts[1]; $ny = [double]$parts[2]; $nz = [double]$parts[3]
                $len = [Math]::Sqrt($nx*$nx + $ny*$ny + $nz*$nz)
                if ([Math]::Abs($len - 1.0) -gt 0.001) { $badNormCount++ }
                $norms.Add(@($nx, $ny, $nz))
            }
            'usemtl' { $curMat = $parts[1]; $usedMats[$curMat] = $true }
            'f' {
                if ($parts.Count -ne 4) { $badIdx++; continue }
                $triCount++
                $vi = @(); $ti = @(); $ni = @()
                for ($k = 1; $k -le 3; $k++) {
                    $toks = $parts[$k] -split '/'
                    $vIdx = [int]$toks[0]; $tIdx = [int]$toks[1]; $nIdx = [int]$toks[2]
                    if ($vIdx -lt 1 -or $vIdx -gt $verts.Count -or $tIdx -lt 1 -or $tIdx -gt $uvs.Count -or $nIdx -lt 1 -or $nIdx -gt $norms.Count) {
                        $badIdx++; continue
                    }
                    $vi += ($vIdx - 1); $ti += ($tIdx - 1); $ni += ($nIdx - 1)
                }
                if ($vi.Count -ne 3) { continue }

                $p0 = $verts[$vi[0]]; $p1 = $verts[$vi[1]]; $p2 = $verts[$vi[2]]
                $e1 = @(($p1[0]-$p0[0]), ($p1[1]-$p0[1]), ($p1[2]-$p0[2]))
                $e2 = @(($p2[0]-$p0[0]), ($p2[1]-$p0[1]), ($p2[2]-$p0[2]))
                $cx = $e1[1]*$e2[2] - $e1[2]*$e2[1]
                $cy = $e1[2]*$e2[0] - $e1[0]*$e2[2]
                $cz = $e1[0]*$e2[1] - $e1[1]*$e2[0]
                $area2 = [Math]::Sqrt($cx*$cx + $cy*$cy + $cz*$cz)
                if ($area2 -lt 1e-6) { $degenCount++ }

                $n0 = $norms[$ni[0]]
                $dot = ($cx*$n0[0] + $cy*$n0[1] + $cz*$n0[2])
                if ($dot -le 0.0) { $windingErr++ }
                if ($checkFrontMinusX) {
                    if ([Math]::Abs($n0[0] + 1.0) -gt 0.001 -or [Math]::Abs($n0[1]) -gt 0.001 -or [Math]::Abs($n0[2]) -gt 0.001) {
                        $frontNormOk = $false
                    }
                }

                # Undirected edge keys for manifold check (by vertex index)
                for ($e = 0; $e -lt 3; $e++) {
                    $a = $vi[$e]; $b = $vi[($e + 1) % 3]
                    $key = if ($a -lt $b) { "$a-$b" } else { "$b-$a" }
                    if ($edgeCounts.ContainsKey($key)) { $edgeCounts[$key]++ } else { $edgeCounts[$key] = 1 }
                }
            }
        }
    }

    $minX = ($verts | ForEach-Object { $_[0] } | Measure-Object -Minimum).Minimum
    $maxX = ($verts | ForEach-Object { $_[0] } | Measure-Object -Maximum).Maximum
    $minY = ($verts | ForEach-Object { $_[1] } | Measure-Object -Minimum).Minimum
    $maxY = ($verts | ForEach-Object { $_[1] } | Measure-Object -Maximum).Maximum
    $minZ = ($verts | ForEach-Object { $_[2] } | Measure-Object -Minimum).Minimum
    $maxZ = ($verts | ForEach-Object { $_[2] } | Measure-Object -Maximum).Maximum

    $sizeX = $maxX - $minX; $sizeY = $maxY - $minY; $sizeZ = $maxZ - $minZ
    $cenX = ($maxX + $minX) / 2.0; $cenY = ($maxY + $minY) / 2.0; $cenZ = ($maxZ + $minZ) / 2.0

    $boundsOk = ([Math]::Abs($sizeX - $expX) -lt 0.001) -and ([Math]::Abs($sizeY - $expY) -lt 0.001) -and ([Math]::Abs($sizeZ - $expZ) -lt 0.001)
    $pivotOk  = ([Math]::Abs($cenX) -lt 0.001) -and ([Math]::Abs($cenY) -lt 0.001) -and ([Math]::Abs($cenZ) -lt 0.001)

    $nonManifold = 0
    if ($expectClosed) {
        foreach ($cnt in $edgeCounts.Values) {
            if ($cnt -ne 2) { $nonManifold++ }
        }
    }

    $matsOk = $true
    foreach ($m in $expectMats) {
        if (-not $usedMats.ContainsKey($m) -or -not $mtlMats.ContainsKey($m)) { $matsOk = $false }
    }
    foreach ($m in $usedMats.Keys) {
        if (-not $mtlMats.ContainsKey($m)) { $matsOk = $false }
    }

    $ok = $boundsOk -and $pivotOk -and ($badIdx -eq 0) -and ($degenCount -eq 0) -and ($badNormCount -eq 0) -and ($windingErr -eq 0) -and ($uvOut -eq 0) -and ($nonManifold -eq 0) -and $matsOk -and $frontNormOk
    if (-not $ok) { $script:failed = $true }
    $status = if ($ok) { 'PASS' } else { 'FAIL' }
    Write-Host ("[{0}] {1}: verts={2}, tris={3}, size=({4}x{5}x{6} cm), pivot=({7},{8},{9}), mats=[{10}]" -f `
        $status, $name, $verts.Count, $triCount, $sizeX, $sizeY, $sizeZ, $cenX, $cenY, $cenZ, (($usedMats.Keys | Sort-Object) -join ', '))
    if (-not $ok) {
        Write-Host "       details: boundsOk=$boundsOk pivotOk=$pivotOk badIdx=$badIdx degen=$degenCount badNorm=$badNormCount windingErr=$windingErr uvOut=$uvOut nonManifold=$nonManifold matsOk=$matsOk frontNormOk=$frontNormOk"
    }
}

Write-Host "=== Milestone 1 Base Mesh Verification ==="
Test-ObjMesh 'SM_SpriteQuad'   0.0  100.0 100.0 $false @('Mat_Sprite')                      $true
Test-ObjMesh 'SM_BorderWall_H' 12.0 824.0 12.0  $true  @('Mat_WallBody', 'Mat_WallNeonTrim') $false
Test-ObjMesh 'SM_BorderWall_V' 12.0 12.0  900.0 $true  @('Mat_WallBody', 'Mat_WallNeonTrim') $false

if ($failed) { exit 1 }
Write-Host "`nAll Milestone 1 mesh checks PASSED."
