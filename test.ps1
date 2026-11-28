# Converts generated samples to every menu target and reports any failure.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\ZeeConvert-AIO.ps1"
$dir = Join-Path $env:TEMP ("ZeeConvertTest-" + [guid]::NewGuid())
$null = New-Item -ItemType Directory $dir
$ff = Find-FFmpeg
& $ff -hide_banner -loglevel error -f lavfi -i testsrc=d=1:s=321x241:r=15 -f lavfi -i sine=d=1 -c:v libx264 -pix_fmt yuv444p -c:a aac -shortest "$dir\video.mp4"
& $ff -hide_banner -loglevel error -f lavfi -i sine=d=1 "$dir\audio.wav"
& $ff -hide_banner -loglevel error -f lavfi -i testsrc=d=1:s=320x240 -frames:v 1 -update 1 "$dir\image 100%d.png"
& $ff -hide_banner -loglevel error -f lavfi -i testsrc=d=1:s=640x240 -frames:v 1 "$dir\wide.webp"
Set-Content "$dir\text.txt" "Hello ZeeConvert`r`nSecond line"
Set-Content "$dir\table.csv" "Name,Score`r`nAna,10`r`nBen,20"
Invoke-Convert "$dir\text.txt" 'docx' | Out-Null
Invoke-Convert "$dir\table.csv" 'xlsx' | Out-Null
Invoke-Convert "$dir\text.docx" 'pptx' | Out-Null
Invoke-Convert "$dir\text.docx" 'pdf' | Out-Null

$fail = 0; $ok = 0
foreach ($src in 'text.docx','table.xlsx','text.pptx','text.pdf','video.mp4','audio.wav','image 100%d.png','wide.webp') {
    $e = [IO.Path]::GetExtension($src).TrimStart('.')
    foreach ($t in Get-Targets $e) {
        try {
            $out = Invoke-Convert "$dir\$src" $t
            if (-not (Test-Path -LiteralPath $out)) { throw 'missing output' }
            $ok++
        } catch { $fail++; Write-Host "FAIL $src -> ${t}: $($_.Exception.Message)" }
    }
}
# A folder of images becomes one PDF, a page per image, named after the folder.
$pics = Join-Path $dir 'Pics'; $null = New-Item -ItemType Directory $pics
Copy-Item "$dir\wide.webp" "$pics\10.webp"; Copy-Item -LiteralPath "$dir\image 100%d.png" "$pics\2.png"; Set-Content "$pics\notes.txt" 'skip me'
try {
    $pdf = Invoke-Convert $pics 'pdf' @{ Paper = 'Folio (8.5 x 13 in)' }
    $text = [IO.File]::ReadAllText($pdf)
    $boxes = [regex]::Matches($text, 'MediaBox\[[^\]]+\]') | ForEach-Object Value
    $widths = [regex]::Matches($text, '/Width (\d+)') | ForEach-Object { $_.Groups[1].Value }
    if ((Split-Path $pdf -Leaf) -ne 'Pics.pdf') { throw "named $(Split-Path $pdf -Leaf)" }
    # Both images are wider than tall, so both pages are landscape Folio.
    if (($boxes -join ',') -ne 'MediaBox[0 0 936 612],MediaBox[0 0 936 612]') { throw "pages: $($boxes -join ',')" }
    # Name order puts 2.png (320 wide) before 10.webp (640 wide); plain text order would not.
    if (($widths -join ',') -ne '320,640') { throw "page order: $($widths -join ',')" }
    if ((Get-PlannedName $pics 'pdf') -ne 'Pics (1).pdf') { throw 'planned name ignores the existing PDF' }
    $ok++
} catch { $fail++; Write-Host "FAIL folder -> pdf: $($_.Exception.Message)" }
# A second run must not replace the first output.
$a = Invoke-Convert "$dir\audio.wav" 'mp3'; $b = Invoke-Convert "$dir\audio.wav" 'mp3'
if ($a -eq $b) { $fail++; Write-Host 'FAIL overwrite protection' }
Write-Host "passed=$ok failed=$fail"
Remove-Item -LiteralPath $dir -Recurse -Force
Exit-Now ([int][bool]$fail)
