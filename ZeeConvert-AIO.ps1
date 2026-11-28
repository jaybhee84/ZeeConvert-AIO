# ZeeConvert-AIO: Explorer right-click file converter. Run install.cmd to add the menu.
param([string]$To, [string]$Path, [switch]$Install, [switch]$Uninstall, [switch]$Quiet, [switch]$Chooser)
$ErrorActionPreference = 'Stop'

$Version = '1.0.0'   # bump, commit and push to main to publish a release (see .github/workflows/release.yml)
$Repo = 'jaybhee84/ZeeConvert-AIO'

$InstallDir = "$env:LOCALAPPDATA\Programs\ZeeConvert-AIO"
$Icon = Join-Path $InstallDir 'ZeeConvert-AIO.ico'
$UninstallKey ='Software\Microsoft\Windows\CurrentVersion\Uninstall\ZeeConvert-AIO'
$CommandClsid = '{41C4AF67-6D69-4C6F-879B-6F6E37A9D7D1}'

# PDF paper sizes: Windows/Excel paper code, then width and height in points.
$PaperSizes = [ordered]@{ 'A4' = 9, 595.3, 841.9; 'Letter' = 1, 612, 792; 'Legal' = 5, 612, 1008; 'Folio (8.5 x 13 in)' = 14, 612, 936 }

$WordFmt  = @{ docx=16; doc=0; odt=23; rtf=6; txt=7; html=10; pdf=17 }
$ExcelFmt = @{ xlsx=51; xls=56; ods=60; csv=62; txt=42; html=44 }
$PptFmt   = @{ pptx=24; ppt=1; odp=35; pdf=32 }

$WordIn  = 'doc','docx','docm','dotx','rtf','odt','txt','pdf'
$ExcelIn = 'xls','xlsx','xlsm','xlsb','ods','csv'
$PptIn   = 'ppt','pptx','pptm','pps','ppsx','odp'
$DocOut  = 'pdf','docx','doc','odt','rtf','txt','html','xlsx','xls','ods','csv','pptx','ppt','odp','png','jpg'

$VideoIn  = 'mp4','mkv','avi','mov','webm','wmv','flv','mpg','mpeg','m4v','ts','mts','m2ts','3gp','ogv','vob'
$AudioIn  = 'mp3','wav','aac','flac','ogg','m4a','wma','opus','aiff','aif','amr','ac3'
$ImageIn  = 'png','jpg','jpeg','webp','bmp','gif','tif','tiff','ico'
$VideoOut = 'mp4','mkv','avi','mov','webm','wmv','flv','mpg','m4v','ts','3gp','gif'
$AudioOut = 'mp3','wav','aac','flac','ogg','m4a','wma','opus','aiff'
$ImageOut = 'png','jpg','webp','bmp','gif','tiff','ico','docx','xlsx'

$H264 = '-c:v','libx264','-crf','20','-pix_fmt','yuv420p','-vf','scale=trunc(iw/2)*2:trunc(ih/2)*2','-c:a','aac','-b:a','192k'
$VideoArgs = @{
    mp4=$H264; mkv=$H264; mov=$H264; m4v=$H264; ts=$H264; flv=$H264; '3gp'=$H264
    avi  = '-c:v','mpeg4','-q:v','3','-c:a','libmp3lame','-q:a','2','-ac','2'
    webm = '-c:v','libvpx-vp9','-crf','32','-b:v','0','-row-mt','1','-c:a','libopus'
    wmv  = '-c:v','wmv2','-q:v','3','-pix_fmt','yuv420p','-vf','scale=trunc(iw/2)*2:trunc(ih/2)*2','-c:a','wmav2','-b:a','192k'
    mpg  = '-c:v','mpeg2video','-q:v','3','-c:a','mp2','-b:a','192k','-ac','2'
    gif  = '-an','-vf','fps=12,scale=min(640\,iw):-2:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse'
}
$AudioArgs = @{
    mp3  = '-c:a','libmp3lame','-q:a','2','-ac','2'
    wav  = ,'-c:a' + 'pcm_s16le'
    aac  = '-c:a','aac','-b:a','192k'
    m4a  = '-c:a','aac','-b:a','192k'
    flac = '-c:a','flac'
    ogg  = '-c:a','libvorbis','-q:a','5'
    wma  = '-c:a','wmav2','-b:a','192k'
    opus = '-c:a','libopus','-b:a','128k'
    aiff = '-c:a','pcm_s16be'
}

function Get-Targets($ext) {
    $list = if ($ext -in $WordIn + $ExcelIn + $PptIn) { $DocOut }
            elseif ($ext -in $VideoIn) { $VideoOut + $AudioOut }
            elseif ($ext -in $AudioIn) { $AudioOut }
        elseif ($ext -in $ImageIn) { $ImageOut + 'pdf' }
    $same = @{ jpeg='jpg'; tif='tiff'; aif='aiff'; mpeg='mpg' }[$ext]
    $list | Where-Object { $_ -ne $ext -and $_ -ne $same }
}

function Set-Menu([bool]$add) {
    $hkcu = [Microsoft.Win32.Registry]::CurrentUser
    # Every supported file type, plus folders (their images become a PDF).
    $types = @($WordIn + $ExcelIn + $PptIn + $VideoIn + $AudioIn + $ImageIn | ForEach-Object { "SystemFileAssociations\.$_" }) + 'Directory'
    foreach ($type in $types) {
        $root = "Software\Classes\$type\shell\ZeeConvert-AIO"
        $hkcu.DeleteSubKeyTree($root, $false)
        if (-not $add) { continue }
        $k = $hkcu.CreateSubKey($root)
        $k.SetValue('ExplorerCommandHandler', $CommandClsid); $k.SetValue('Icon', $Icon); $k.Close()
    }
    $clsid = "Software\Classes\CLSID\$CommandClsid"
    $hkcu.DeleteSubKeyTree($clsid, $false)
    if (-not $add) { return }
    $server = $hkcu.CreateSubKey("$clsid\InprocServer32")
    $server.SetValue('', (Join-Path $InstallDir 'ZeeConvert-Shell.dll')); $server.SetValue('ThreadingModel', 'Apartment'); $server.Close()
}

# Windows 11 only puts items in its main right-click menu for app packages; Set-Menu is the "Show more options" fallback.
function Add-MenuPackage {
    $cer = Join-Path $PSScriptRoot 'ZeeConvert-AIO.cer'
    $thumb = (New-Object Security.Cryptography.X509Certificates.X509Certificate2 $cer).Thumbprint
    if (-not (Test-Path "Cert:\LocalMachine\TrustedPeople\$thumb")) {
        # Windows installs a package only if the PC trusts its signer, and adding that trust needs admin once.
        Start-Process certutil.exe -ArgumentList '-addstore', 'TrustedPeople', "`"$cer`"" -Verb RunAs -WindowStyle Hidden -Wait
        if (-not (Test-Path "Cert:\LocalMachine\TrustedPeople\$thumb")) { throw 'the ZeeConvert-AIO certificate was not trusted' }
    }
    Add-AppxPackage -Path (Join-Path $PSScriptRoot 'ZeeConvert-AIO.msix') -ExternalLocation $InstallDir -ForceUpdateFromAnyVersion
}

# Once a day, offers the newest GitHub release and runs its setup.
function Update-App {
    $stamp = Join-Path $InstallDir 'last-update-check'
    if ((Test-Path $stamp) -and (Get-Item $stamp).LastWriteTime -gt (Get-Date).AddDays(-1)) { return }
    $null = New-Item -ItemType File -Force $stamp
    [Net.ServicePointManager]::SecurityProtocol = 'Tls12'
    $rel = Invoke-RestMethod "https://api.github.com/repos/$Repo/releases/latest" -TimeoutSec 5
    if ([version]$rel.tag_name.TrimStart('v') -le [version]$Version) { return }
    $asset = $rel.assets | Where-Object name -eq 'ZeeConvert-AIO-Setup.exe' | Select-Object -First 1
    if (-not $asset) { return }
    Add-Type -AssemblyName System.Windows.Forms
    if ([Windows.Forms.MessageBox]::Show("ZeeConvert-AIO $($rel.tag_name.TrimStart('v')) is available (you have $Version).`n`nUpdate now?", 'ZeeConvert-AIO update', 'YesNo', 'Information') -ne 'Yes') { return }
    $setup = Join-Path $env:TEMP "ZeeConvert-AIO-Setup-$($rel.tag_name).exe"
    Invoke-WebRequest $asset.browser_download_url -OutFile $setup -UseBasicParsing
    Start-Process $setup '/update'
}

function Find-FFmpeg {
    $cmd = Get-Command ffmpeg -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    # Explorer keeps its old PATH right after winget installs FFmpeg.
    $link = "$env:LOCALAPPDATA\Microsoft\WinGet\Links\ffmpeg.exe"
    if (Test-Path $link) { return $link }
    $pkg = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Filter ffmpeg.exe -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($pkg) { return $pkg.FullName }
    throw 'FFmpeg is missing. Run install.cmd again.'
}

function Convert-Media($in, $out, $ext, $srcExt) {
    $inArgs = @('-hide_banner', '-loglevel', 'error', '-stats', '-nostdin')
    # Stops a literal % in an image filename being read as a numbered sequence.
    # -f image2 is needed or FFmpeg picks a single-image reader that rejects -pattern_type.
    if ($srcExt -in 'png','jpg','jpeg','bmp','tif','tiff','webp') { $inArgs += '-f', 'image2', '-pattern_type', 'none' }
    $a = if ($ext -in $AudioOut) { @('-vn') + $AudioArgs[$ext] }
         elseif ($srcExt -in $ImageIn) {
             if ($ext -eq 'ico') { '-frames:v', '1', '-vf', 'scale=min(256\,iw):min(256\,ih):force_original_aspect_ratio=decrease' }
             elseif ($ext -eq 'gif') { '-vf', 'split[a][b];[a]palettegen[p];[b][p]paletteuse' }
             else { '-frames:v', '1', '-update', '1' }
         }
         else { $VideoArgs[$ext] }
    # FFmpeg logs to stderr, which Stop would treat as fatal when run without a console.
    $ErrorActionPreference = 'Continue'
    $log = & (Find-FFmpeg) @inArgs -i $in @a -y $out 2>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE) { throw "FFmpeg failed with code ${LASTEXITCODE}: $(@($log)[-1])" }
}

# shortcut: multi-frame GIF/TIFF give only the first frame, add a page loop if people need multi-page TIFFs.
# Returns @{ Jpg; W; H } for any image: PDF pages hold JPEG, which has no transparency, so it is flattened onto white.
function Get-PdfImage($in, $work) {
    # FFmpeg first turns any input (webp, ico...) into a PNG that System.Drawing can read.
    $png = Join-Path $work 'page.png'
    Convert-Media $in $png 'png' ([IO.Path]::GetExtension($in).TrimStart('.').ToLower())
    Add-Type -AssemblyName System.Drawing
    $src = [Drawing.Image]::FromFile($png)
    try {
        $iw = $src.Width; $ih = $src.Height
        $bmp = New-Object Drawing.Bitmap $iw, $ih, ([Drawing.Imaging.PixelFormat]::Format24bppRgb)
        $g = [Drawing.Graphics]::FromImage($bmp); $g.Clear([Drawing.Color]::White); $g.DrawImage($src, 0, 0, $iw, $ih); $g.Dispose()
        $enc = [Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object MimeType -eq 'image/jpeg'
        $ep = New-Object Drawing.Imaging.EncoderParameters 1
        $ep.Param[0] = New-Object Drawing.Imaging.EncoderParameter ([Drawing.Imaging.Encoder]::Quality), 92L
        $ms = New-Object IO.MemoryStream; $bmp.Save($ms, $enc, $ep); $bmp.Dispose()
        @{ Jpg = $ms.ToArray(); W = $iw; H = $ih }
    } finally { $src.Dispose(); Remove-Item -LiteralPath $png -ErrorAction SilentlyContinue }
}

# Writes the PDF itself, one image per page ("Microsoft Print to PDF" has no Folio size).
# Pages go straight to the file one at a time, so a folder of big photos doesn't fill memory.
function Save-ImagesPdf($files, $out, $work, $opts) {
    $size = $PaperSizes[$(if ($opts -and $opts.Paper) { $opts.Paper } else { 'A4' })]
    $inv = [Globalization.CultureInfo]::InvariantCulture  # PDF numbers always use a dot
    $n = @($files).Count
    $fs = [IO.File]::Create($out); $offs = New-Object Collections.Generic.List[long]
    try {
        $put = { param($s) $b = [Text.Encoding]::ASCII.GetBytes($s); $fs.Write($b, 0, $b.Length) }
        $obj = { param($body) $offs.Add($fs.Position); & $put "$($offs.Count) 0 obj`n$body`nendobj`n" }
        & $put "%PDF-1.4`n"
        & $obj '<</Type/Catalog/Pages 2 0 R>>'
        & $obj "<</Type/Pages/Kids[$((0..($n - 1) | ForEach-Object { "$(3 + 3 * $_) 0 R" }) -join ' ')]/Count $n>>"
        foreach ($f in $files) {
            $img = Get-PdfImage $f $work
            $pw = $size[1]; $ph = $size[2]
            if ($img.W -gt $img.H) { $pw, $ph = $ph, $pw }  # wide images get a landscape page
            $m = 28; $k = [math]::Min(($pw - 2 * $m) / $img.W, ($ph - 2 * $m) / $img.H)
            $draw = [string]::Format($inv, 'q {0:0.##} 0 0 {1:0.##} {2:0.##} {3:0.##} cm /Im0 Do Q', $img.W * $k, $img.H * $k, ($pw - $img.W * $k) / 2, ($ph - $img.H * $k) / 2)
            $box = [string]::Format($inv, '[0 0 {0:0.##} {1:0.##}]', $pw, $ph)
            $p = $offs.Count + 1
            & $obj "<</Type/Page/Parent 2 0 R/MediaBox$box/Resources<</XObject<</Im0 $($p + 1) 0 R>>>>/Contents $($p + 2) 0 R>>"
            $offs.Add($fs.Position)
            & $put "$($p + 1) 0 obj`n<</Type/XObject/Subtype/Image/Width $($img.W)/Height $($img.H)/ColorSpace/DeviceRGB/BitsPerComponent 8/Filter/DCTDecode/Length $($img.Jpg.Length)>>`nstream`n"
            $fs.Write($img.Jpg, 0, $img.Jpg.Length); & $put "`nendstream`nendobj`n"
            & $obj "<</Length $($draw.Length)>>`nstream`n$draw`nendstream"
        }
        $xref = $fs.Position
        & $put "xref`n0 $($offs.Count + 1)`n0000000000 65535 f `n"
        foreach ($o in $offs) { & $put (('{0:D10} 00000 n ' -f $o) + "`n") }  # each xref line is exactly 20 bytes
        & $put "trailer`n<</Size $($offs.Count + 1)/Root 1 0 R>>`nstartxref`n$xref`n%%EOF`n"
    } finally { $fs.Dispose() }
}

# Images directly inside a folder, in Explorer's order (2 before 10).
function Get-FolderImages($dir) {
    Get-ChildItem -LiteralPath $dir -File | Where-Object { $_.Extension.TrimStart('.').ToLower() -in $ImageIn } |
        Sort-Object { [regex]::Replace($_.Name, '\d+', { $args[0].Value.PadLeft(20, '0') }) } | ForEach-Object FullName
}

function Save-Word($in, $out, $opts) {
    $ext = [IO.Path]::GetExtension($out).TrimStart('.')
    $app = New-Object -ComObject Word.Application
    try {
        $app.Visible = $false; $app.DisplayAlerts = 0
        $app.AutomationSecurity = 3  # never run macros from the file being converted
        # The dummy password makes protected files fail instead of hanging on a hidden prompt.
        $doc = $app.Documents.Open($in, $false, $true, $false, 'zee-no-password')
        if ($opts -and $opts.Paper) {
            # Only this copy changes (the file is open read-only); each section keeps its orientation.
            foreach ($s in $doc.Sections) {
                $w = $PaperSizes[$opts.Paper][1]; $h = $PaperSizes[$opts.Paper][2]
                if ($s.PageSetup.Orientation -eq 1) { $w, $h = $h, $w }
                $s.PageSetup.PageWidth = $w; $s.PageSetup.PageHeight = $h
            }
        }
        # Word hangs under automation unless these optional arguments are passed.
        $doc.SaveAs2([string]$out, [int]$WordFmt[$ext], $false, '', $false)
        $doc.Close(0)
    } finally { $app.Quit([ref]0) }
}

function Save-ImageWord($in, $out) {
    $app = New-Object -ComObject Word.Application
    try {
        $app.Visible = $false; $app.DisplayAlerts = 0
        $doc = $app.Documents.Add()
        $null = $doc.InlineShapes.AddPicture($in, $false, $true)
        $doc.SaveAs2([string]$out, [int]$WordFmt.docx)
        $doc.Close(0)
    } finally { $app.Quit([ref]0) }
}

function Save-Excel($in, $out, $opts) {
    $ext = [IO.Path]::GetExtension($out).TrimStart('.')
    $app = New-Object -ComObject Excel.Application
    try {
        $app.Visible = $false; $app.DisplayAlerts = $false
        $app.AutomationSecurity = 3
        $wb = $app.Workbooks.Open($in, 0, $true, [Type]::Missing, 'zee-no-password')
        if ($ext -eq 'pdf') {
            if ($opts -and ($opts.Paper -or $opts.Fit)) {
                # Only this copy changes: the workbook is open read-only and never saved.
                $app.PrintCommunication = $false  # batch the changes; each one otherwise waits on the printer
                foreach ($s in $wb.Worksheets) {
                    if ($opts.Paper) { $s.PageSetup.PaperSize = $PaperSizes[$opts.Paper][0] }
                    if ($opts.Fit) { $s.PageSetup.Zoom = $false; $s.PageSetup.FitToPagesWide = 1; $s.PageSetup.FitToPagesTall = 1 }
                }
                $app.PrintCommunication = $true
            }
            $wb.ExportAsFixedFormat(0, $out)
        }
        elseif ($ext -in 'csv','txt' -and $wb.Worksheets.Count -gt 1) {
            # These formats hold one sheet, so write one file per sheet rather than drop data.
            $dir = Split-Path $out
            $names = @(foreach ($s in $wb.Worksheets) { $s.Name })
            for ($i = 1; $i -le $names.Count; $i++) {
                $safe = $names[$i-1] -replace '[\\/:*?"<>|]', '_'
                $wb.Worksheets.Item($i).Activate()
                $wb.SaveAs((Join-Path $dir "$safe.$ext"), $ExcelFmt[$ext])
            }
        }
        else { $wb.SaveAs($out, $ExcelFmt[$ext]) }
        $wb.Close($false)
    } finally { $app.Quit() }
}

function Save-ImageExcel($in, $out) {
    $app = New-Object -ComObject Excel.Application
    try {
        $app.Visible = $false; $app.DisplayAlerts = $false
        $wb = $app.Workbooks.Add()
        $sheet = $wb.Worksheets.Item(1)
        $null = $sheet.Shapes.AddPicture($in, 0, -1, 10, 10, -1, -1)
        $wb.SaveAs([string]$out, [int]$ExcelFmt.xlsx)
        $wb.Close($false)
    } finally { $app.Quit() }
}

function Save-Ppt($in, $out) {
    $ext = [IO.Path]::GetExtension($out).TrimStart('.')
    $app = New-Object -ComObject PowerPoint.Application
    try {
        $app.AutomationSecurity = 3
        $p = $app.Presentations.Open($in, -1, 0, 0)
        $p.SaveAs($out, $PptFmt[$ext])
        $p.Close()
    # PowerPoint shares one process, so never quit while the user has decks open.
    } finally { if ($app.Presentations.Count -eq 0) { $app.Quit() } }
}

function Save-Source($in, $srcExt, $out, $opts) {
    if ($srcExt -in $WordIn) { Save-Word $in $out $opts }
    elseif ($srcExt -in $ExcelIn) { Save-Excel $in $out $opts }
    else { Save-Ppt $in $out }
}

function Save-PdfPages($pdf, $dir, $ext) {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime, System.Drawing
    $null = [Windows.Storage.StorageFile, Windows.Storage, ContentType=WindowsRuntime]
    $null = [Windows.Data.Pdf.PdfDocument, Windows.Data.Pdf, ContentType=WindowsRuntime]
    $null = [Windows.Storage.Streams.InMemoryRandomAccessStream, Windows.Storage.Streams, ContentType=WindowsRuntime]
    $ext2 = [System.WindowsRuntimeSystemExtensions].GetMethods()
    $asOp = $ext2 | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' }
    $asAct = $ext2 | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncAction' }
    function Wait-Op($op, [type]$t) { $task = $asOp.MakeGenericMethod($t).Invoke($null, @($op)); $task.Wait(); $task.Result }

    $file = Wait-Op ([Windows.Storage.StorageFile]::GetFileFromPathAsync($pdf)) ([Windows.Storage.StorageFile])
    $doc = Wait-Op ([Windows.Data.Pdf.PdfDocument]::LoadFromFileAsync($file)) ([Windows.Data.Pdf.PdfDocument])
    $format = if ($ext -eq 'jpg') { [Drawing.Imaging.ImageFormat]::Jpeg } else { [Drawing.Imaging.ImageFormat]::Png }
    for ($i = 0; $i -lt $doc.PageCount; $i++) {
        $page = $doc.GetPage($i)
        $opt = New-Object Windows.Data.Pdf.PdfPageRenderOptions
        $opt.DestinationWidth = [uint32]($page.Size.Width * 2)
        $opt.BackgroundColor = [Windows.UI.Color]::FromArgb(255, 255, 255, 255)
        $mem = New-Object Windows.Storage.Streams.InMemoryRandomAccessStream
        $asAct.Invoke($null, @($page.RenderToStreamAsync($mem, $opt))).Wait()
        $stream = [System.IO.WindowsRuntimeStreamExtensions]::AsStream($mem)
        $img = [Drawing.Image]::FromStream($stream)
        $img.Save((Join-Path $dir ('page-{0:d3}.{1}' -f ($i + 1), $ext)), $format)
        $img.Dispose(); $stream.Dispose(); $mem.Dispose(); $page.Dispose()
    }
}

# PowerShell 5.1 crashes during normal exit after using the Windows PDF renderer.
function Exit-Now([uint32]$code) {
    Add-Type -Namespace ZeeConvertAio -Name Native -MemberDefinition '[DllImport("kernel32")] public static extern IntPtr GetCurrentProcess(); [DllImport("kernel32")] public static extern bool TerminateProcess(IntPtr h, uint c);'
    $null = [ZeeConvertAio.Native]::TerminateProcess([ZeeConvertAio.Native]::GetCurrentProcess(), $code)
}

function New-DeckFromImages($imgDir, $out) {
    $ext = [IO.Path]::GetExtension($out).TrimStart('.')
    $files = @(Get-ChildItem $imgDir -Filter *.png | Sort-Object Name)
    Add-Type -AssemblyName System.Drawing
    $first = [Drawing.Image]::FromFile($files[0].FullName)
    $ratio = $first.Height / $first.Width; $first.Dispose()
    $app = New-Object -ComObject PowerPoint.Application
    try {
        $p = $app.Presentations.Add(0)
        $p.PageSetup.SlideWidth = 960; $p.PageSetup.SlideHeight = [math]::Min(960 * $ratio, 1500)
        $w = $p.PageSetup.SlideWidth; $h = $p.PageSetup.SlideHeight
        for ($i = 0; $i -lt $files.Count; $i++) {
            $slide = $p.Slides.Add($i + 1, 12)
            $null = $slide.Shapes.AddPicture($files[$i].FullName, 0, -1, 0, 0, $w, $h)
        }
        $p.SaveAs($out, $PptFmt[$ext])
        $p.Close()
    } finally { if ($app.Presentations.Count -eq 0) { $app.Quit() } }
}

function Convert-Document($in, $out, $ext, $srcExt, $work, $opts) {
    $family = if ($srcExt -in $WordIn) { $WordFmt } elseif ($srcExt -in $ExcelIn) { $ExcelFmt } else { $PptFmt }
    if ($ext -eq 'pdf' -or $family.ContainsKey($ext)) { return Save-Source $in $srcExt $out $opts }

    # Every other pair goes through PDF, the one format all three Office apps can reach.
    $pdf = if ($srcExt -eq 'pdf') { $in } else { $p = Join-Path $work 'mid.pdf'; Save-Source $in $srcExt $p; $p }
    if ($WordFmt.ContainsKey($ext)) { Save-Word $pdf $out }
    elseif ($ExcelFmt.ContainsKey($ext)) {
        $html = Join-Path $work 'mid.html'
        Save-Word $(if ($srcExt -in $WordIn) { $in } else { $pdf }) $html
        Save-Excel $html $out
    }
    elseif ($PptFmt.ContainsKey($ext)) {
        $pages = Join-Path $work 'pages'; $null = New-Item -ItemType Directory $pages
        Save-PdfPages $pdf $pages 'png'
        New-DeckFromImages $pages $out
    }
    else { Save-PdfPages $pdf (Split-Path $out) $ext }
}

function Get-FreePath($base, $suffix) {
    $p = "$base$suffix"; $n = 1
    while (Test-Path -LiteralPath $p) { $p = "$base ($n)$suffix"; $n++ }
    $p
}

# Where the output goes: next to the input, named after it, never over an existing file.
# $multi: the output is a folder of files (e.g. one image per page).
function Get-DestPath($in, $ext, $multi) {
    $name = if (Test-Path -LiteralPath $in -PathType Container) { Split-Path $in -Leaf } else { [IO.Path]::GetFileNameWithoutExtension($in) }
    $base = Join-Path (Split-Path $in) $name
    if ($multi) { Get-FreePath "$base ($ext)" '' } else { Get-FreePath $base ".$ext" }
}

# The name shown before converting; a document turned into images usually becomes a folder of pages.
function Get-PlannedName($in, $ext) {
    $srcExt = [IO.Path]::GetExtension($in).TrimStart('.').ToLower()
    $multi = -not (Test-Path -LiteralPath $in -PathType Container) -and $srcExt -in $WordIn + $ExcelIn + $PptIn -and $ext -in 'png', 'jpg'
    $p = Split-Path (Get-DestPath $in $ext $multi) -Leaf
    if ($multi) { "$p (folder)" } else { $p }
}

# $opts (PDF only): @{ Paper = a $PaperSizes key or $null for the file's own; Fit = $true to fit each Excel sheet on one page }
function Invoke-Convert($in, $ext, $opts) {
    $in = (Resolve-Path -LiteralPath $in).ProviderPath
    $folder = Test-Path -LiteralPath $in -PathType Container
    $srcExt = if ($folder) { '' } else { [IO.Path]::GetExtension($in).TrimStart('.').ToLower() }
    if ($folder) { if ($ext -ne 'pdf') { throw 'A folder can only be converted to PDF.' } }
    elseif ($ext -notin (Get-Targets $srcExt)) { throw "Cannot convert .$srcExt to .$ext." }
    $work = Join-Path $env:TEMP ("ZeeConvert-AIO-" + [guid]::NewGuid())
    $result = Join-Path $work 'out'
    $null = New-Item -ItemType Directory $result
    $mutex = $null
    try {
        $outFile = Join-Path $result "result.$ext"
        if ($folder) {
            $pics = @(Get-FolderImages $in)
            if (-not $pics) { throw "There are no images in this folder. Supported: $($ImageIn -join ', ')." }
            Save-ImagesPdf $pics $outFile $work $opts
        } elseif ($srcExt -in $ImageIn -and $ext -in 'docx','xlsx') {
            $mutex = New-Object Threading.Mutex($false, 'Local\ZeeConvert-AIO.Office')
            try { $null = $mutex.WaitOne() } catch [Threading.AbandonedMutexException] {}
            $officeImage = Join-Path $work 'office-image.png'
            Convert-Media $in $officeImage 'png' $srcExt
            if ($ext -eq 'docx') { Save-ImageWord $officeImage $outFile } else { Save-ImageExcel $officeImage $outFile }
        } elseif ($srcExt -in $WordIn + $ExcelIn + $PptIn) {
            # Multi-select starts one process per file, and Office automation must run one at a time.
            $mutex = New-Object Threading.Mutex($false, 'Local\ZeeConvert-AIO.Office')
            try { $null = $mutex.WaitOne() } catch [Threading.AbandonedMutexException] {}
            Convert-Document $in $outFile $ext $srcExt $work $opts
        } elseif ($ext -eq 'pdf') { Save-ImagesPdf @($in) $outFile $work $opts }
        else { Convert-Media $in $outFile $ext $srcExt }

        $items = @(Get-ChildItem -LiteralPath $result)
        if (-not $items -or ($items.Count -eq 1 -and $items[0].Length -eq 0)) { throw 'The conversion produced no output.' }
        # Output only reaches the user's folder after success, and never replaces a file.
        $dest = Get-DestPath $in $ext ($items.Count -gt 1)
        if ($items.Count -eq 1) { Move-Item -LiteralPath $items[0].FullName -Destination $dest }
        else { Move-Item -LiteralPath $result -Destination $dest }
        $dest
    } finally {
        # Office stays running in the background until its COM references are collected.
        [GC]::Collect(); [GC]::WaitForPendingFinalizers(); [GC]::Collect(); [GC]::WaitForPendingFinalizers()
        if ($mutex) { try { $mutex.ReleaseMutex() } catch {}; $mutex.Dispose() }
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function New-RoundRect($x, $y, $w, $h, $r) {
    $p = New-Object Drawing.Drawing2D.GraphicsPath
    $p.AddArc($x, $y, 2*$r, 2*$r, 180, 90); $p.AddArc($x + $w - 2*$r, $y, 2*$r, 2*$r, 270, 90)
    $p.AddArc($x + $w - 2*$r, $y + $h - 2*$r, 2*$r, 2*$r, 0, 90); $p.AddArc($x, $y + $h - 2*$r, 2*$r, 2*$r, 90, 90)
    $p.CloseFigure(); $p
}

function Draw-FileCard($g, $x, $y, $label, $c1, $c2) {
    $shadow = New-RoundRect ($x + 3) ($y + 5) 76 96 10
    $g.FillPath((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(30, 0, 0, 0))), $shadow)
    $card = New-RoundRect $x $y 76 96 10
    $g.FillPath([Drawing.Brushes]::White, $card)
    $g.DrawPath((New-Object Drawing.Pen ([Drawing.Color]::FromArgb(225, 228, 236)), 1.5), $card)
    foreach ($ly in 20, 30, 40) { $g.FillRectangle((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(232, 235, 242))), $x + 12, $y + $ly, 52, 5) }
    $band = New-RoundRect ($x + 8) ($y + 56) 60 28 7
    $g.FillPath((New-Object Drawing.Drawing2D.LinearGradientBrush ([Drawing.PointF]::new($x, 0)), ([Drawing.PointF]::new($x + 76, 0)), $c1, $c2), $band)
    $sf = New-Object Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    $g.DrawString($label, (New-Object Drawing.Font('Segoe UI Semibold', 10)), [Drawing.Brushes]::White, (New-Object Drawing.RectangleF(($x + 8), ($y + 56), 60, 28)), $sf)
}

# Runs Invoke-Convert in the background behind an animated window; returns the saved path.
function Show-Convert($in, $ext, $opts) {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    [Windows.Forms.Application]::EnableVisualStyles()
    $rs = [runspacefactory]::CreateRunspace(); $rs.ApartmentState = 'STA'; $rs.Open()
    $ps = [powershell]::Create(); $ps.Runspace = $rs
    $null = $ps.AddScript('param($s, $p, $t, $o) . $s; Invoke-Convert $p $t $o').AddArgument($PSCommandPath).AddArgument($in).AddArgument($ext).AddArgument($opts)
    $job = $ps.BeginInvoke()
    $state = @{ Tick = 0; Done = $null; Error = $null }
    $srcLabel = if (Test-Path -LiteralPath $in -PathType Container) { 'IMAGES' } else { [IO.Path]::GetExtension($in).TrimStart('.').ToUpper() }
    $dstLabel = $ext.ToUpper()
    $blue = [Drawing.Color]::FromArgb(0, 120, 212); $purple = [Drawing.Color]::FromArgb(124, 58, 237)
    $gray = [Drawing.Color]::FromArgb(110, 118, 135)

    $form = New-Object Windows.Forms.Form
    $form.Text = 'ZeeConvert-AIO'; $form.ClientSize = New-Object Drawing.Size(440, 255)
    $form.FormBorderStyle = 'FixedDialog'; $form.MaximizeBox = $false; $form.StartPosition = 'CenterScreen'
    $form.BackColor = [Drawing.Color]::White; $form.Font = New-Object Drawing.Font('Segoe UI', 9.5)
    $ico = Join-Path $PSScriptRoot 'ZeeConvert-AIO.ico'
    if (Test-Path $ico) { $form.Icon = New-Object Drawing.Icon $ico }
    $canvas = New-Object Windows.Forms.PictureBox; $canvas.SetBounds(0, 0, 440, 150)
    $title = New-Object Windows.Forms.Label; $title.SetBounds(20, 152, 400, 26); $title.TextAlign = 'MiddleCenter'; $title.AutoEllipsis = $true
    $title.Font = New-Object Drawing.Font('Segoe UI Semibold', 11.5); $title.Text = "Converting to $dstLabel..."
    $sub = New-Object Windows.Forms.Label; $sub.SetBounds(20, 178, 400, 22); $sub.TextAlign = 'MiddleCenter'; $sub.AutoEllipsis = $true
    $sub.ForeColor = $gray; $sub.Text = 'Saves as ' + (Get-PlannedName $in $ext)
    $open = New-Object Windows.Forms.Button; $open.Text = 'Open'; $open.SetBounds(70, 212, 95, 30)
    $show = New-Object Windows.Forms.Button; $show.Text = 'Show in folder'; $show.SetBounds(172, 212, 115, 30)
    $close = New-Object Windows.Forms.Button; $close.Text = 'Cancel';$close.SetBounds(294, 212, 76, 30)
    foreach ($b in $open, $show) { $b.Visible = $false }
    $form.Controls.AddRange(@($canvas, $title, $sub, $open, $show, $close)); $form.CancelButton = $close

    $canvas.add_Paint({ param($s, $e)
        $g = $e.Graphics; $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
        $t = $state.Tick
        Draw-FileCard $g 70 28 $srcLabel $gray ([Drawing.Color]::FromArgb(150, 158, 175))
        $bob = if ($state.Done) { 0 } else { [math]::Sin($t / 9) * 3 }
        Draw-FileCard $g 294 (28 + $bob) $dstLabel $blue $purple
        if (-not $state.Done) {
            # Three pages fly along an arc from the source card into the target card.
            for ($i = 0; $i -lt 3; $i++) {
                $p = (($t / 70.0) + $i / 3) % 1
                $x = 150 + $p * 140; $y = 66 - [math]::Sin($p * [math]::PI) * 46
                $a = [int](255 * [math]::Sin($p * [math]::PI))
                $st = $g.Save(); $g.TranslateTransform($x, $y); $g.RotateTransform(-20 + 40 * $p)
                $page = New-RoundRect (-9) (-12) 18 24 3
                $g.FillPath((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb($a, $blue.R + [int](($purple.R - $blue.R) * $p), $blue.G + [int](($purple.G - $blue.G) * $p), $blue.B + [int](($purple.B - $blue.B) * $p)))), $page)
                foreach ($ly in -6, -1, 4) { $g.FillRectangle((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb([int]($a * 0.8), 255, 255, 255))), -5, $ly, 10, 2) }
                $g.Restore($st)
            }
        } else {
            $k = [math]::Min(1, ($t - $state.DoneAt) / 12.0); $r = 17 * $k
            $g.FillEllipse((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(22, 163, 74))), 362 - $r, 32 - $r, 2 * $r, 2 * $r)
            if ($k -ge 1) {
                $pen = New-Object Drawing.Pen ([Drawing.Color]::White), 3.5; $pen.StartCap = 'Round'; $pen.EndCap = 'Round'; $pen.LineJoin = 'Round'
                $g.DrawLines($pen, [Drawing.PointF[]]@([Drawing.PointF]::new(354, 32), [Drawing.PointF]::new(360, 38), [Drawing.PointF]::new(371, 26)))
            }
        }
    })

    $timer = New-Object Windows.Forms.Timer; $timer.Interval = 16
    $timer.add_Tick({
        $state.Tick++; $canvas.Invalidate()
        if ($state.Done -or $state.Error -or -not $job.IsCompleted) {
            if ($state.Done -and $state.Tick - $state.DoneAt -gt 14) { $timer.Stop() }
            return
        }
        try {
            $r = $ps.EndInvoke($job)
            $state.Done = [string]$r[-1]; $state.DoneAt = $state.Tick
            $title.Text = 'Done!'; $sub.Text = 'Saved as ' + (Split-Path $state.Done -Leaf)
            $open.Visible = $true; $show.Visible = $true; $close.Text = 'Close';$form.AcceptButton = $open; $open.Focus()
        } catch {
            $ex = $_.Exception; while ($ex.InnerException) { $ex = $ex.InnerException }
            $state.Error = $ex.Message; $timer.Stop(); $form.Close()
        }
    })
    $open.add_Click({ Start-Process -FilePath $state.Done; $form.Close() })
    $show.add_Click({ Start-Process explorer.exe "/select,`"$($state.Done)`""; $form.Close() })
    $close.add_Click({ $form.Close() })
    # Cancel waits for the stop so Invoke-Convert's cleanup quits Office; exiting first would leave it running and the file locked.
    $form.add_FormClosing({ $timer.Stop(); if (-not $job.IsCompleted) { $form.Hide(); $ps.Stop() } })
    $timer.Start()
    $null = $form.ShowDialog()
    if ($state.Error) { throw $state.Error }
    $state.Done
}

# Asks for the PDF paper size; returns the options for Invoke-Convert, or $null if cancelled.
function Show-PdfOptions($in) {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    [Windows.Forms.Application]::EnableVisualStyles()
    $folder = Test-Path -LiteralPath $in -PathType Container
    $srcExt = if ($folder) { '' } else { [IO.Path]::GetExtension($in).TrimStart('.').ToLower() }
    $excel = $srcExt -in $ExcelIn
    $form = New-Object Windows.Forms.Form
    $form.Text = 'PDF options'; $form.ClientSize = New-Object Drawing.Size(330, $(if ($excel) { 178 } else { 148 }))
    $form.StartPosition = 'CenterScreen'; $form.FormBorderStyle = 'FixedDialog'; $form.MaximizeBox = $false; $form.MinimizeBox = $false
    $form.Font = New-Object Drawing.Font('Segoe UI', 9.5)
    $ico = Join-Path $PSScriptRoot 'ZeeConvert-AIO.ico'
    if (Test-Path $ico) { $form.Icon = New-Object Drawing.Icon $ico }
    $label = New-Object Windows.Forms.Label; $label.Text = 'Paper size:'; $label.SetBounds(15, 12, 300, 22)
    $box = New-Object Windows.Forms.ComboBox; $box.DropDownStyle = 'DropDownList'; $box.SetBounds(15, 36, 300, 26)
    # Images have no page size of their own.
    if (-not $folder -and $srcExt -notin $ImageIn) { $null = $box.Items.Add('Same as file') }
    foreach ($k in $PaperSizes.Keys) { $null = $box.Items.Add($k) }
    $box.SelectedIndex = 0
    $fit = New-Object Windows.Forms.CheckBox; $fit.Text = 'Fit each sheet on one page'; $fit.SetBounds(15, 72, 300, 24); $fit.Checked = $true
    $y = if ($excel) { 104 } else { 74 }
    $name = New-Object Windows.Forms.Label; $name.SetBounds(15, $y, 300, 22); $name.AutoEllipsis = $true
    $name.ForeColor = [Drawing.Color]::FromArgb(110, 118, 135); $name.Text = 'Saves as ' + (Get-PlannedName $in 'pdf')
    $ok = New-Object Windows.Forms.Button; $ok.Text = 'Convert'; $ok.SetBounds(145, $y + 30, 85, 30); $ok.DialogResult = 'OK'
    $cancel = New-Object Windows.Forms.Button; $cancel.Text = 'Cancel'; $cancel.SetBounds(235, $y + 30, 80, 30); $cancel.DialogResult = 'Cancel'
    $form.Controls.AddRange(@($label, $box, $name, $ok, $cancel)); if ($excel) { $form.Controls.Add($fit) }
    $form.AcceptButton = $ok; $form.CancelButton = $cancel
    if ($form.ShowDialog() -ne 'OK') { return $null }
    @{ Paper = $(if ($box.SelectedItem -eq 'Same as file') { $null } else { [string]$box.SelectedItem }); Fit = $excel -and $fit.Checked }
}

if ($MyInvocation.InvocationName -eq '.') { return }  # dot-sourced by test.ps1

# A folder has one target: its images as pages of a PDF.
if ($Chooser -and (Test-Path -LiteralPath $Path -PathType Container)) { $To = 'pdf'; $Chooser = $false }
if ($Chooser) {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $targets = @(Get-Targets ([IO.Path]::GetExtension($Path).TrimStart('.').ToLower()))
    $form = New-Object Windows.Forms.Form
    $form.Text = 'Convert with ZeeConvert-AIO'; $form.Width = 330; $form.Height = 172
    $form.StartPosition = 'CenterScreen'; $form.FormBorderStyle = 'FixedDialog'; $form.MaximizeBox = $false
    $label = New-Object Windows.Forms.Label; $label.Text = 'Convert to:'; $label.Left = 15; $label.Top = 15; $label.Width = 280
    $box = New-Object Windows.Forms.ComboBox; $box.Left = 15; $box.Top = 40; $box.Width = 285; $box.DropDownStyle = 'DropDownList'
    $name = New-Object Windows.Forms.Label; $name.SetBounds(15, 72, 285, 22); $name.AutoEllipsis = $true
    $name.ForeColor = [Drawing.Color]::FromArgb(110, 118, 135)
    $box.add_SelectedIndexChanged({ $name.Text = 'Saves as ' + (Get-PlannedName $Path ([string]$box.SelectedItem).ToLower()) })
    foreach ($target in $targets) { $null = $box.Items.Add($target.ToUpper()) }
    if ($box.Items.Count) { $box.SelectedIndex = 0 }
    $button = New-Object Windows.Forms.Button; $button.Text = 'Convert'; $button.Left = 215; $button.Top = 98; $button.Width = 85
    $button.DialogResult = [Windows.Forms.DialogResult]::OK; $form.Controls.AddRange(@($label,$box,$name,$button)); $form.AcceptButton = $button
    if ($form.ShowDialog() -eq [Windows.Forms.DialogResult]::OK -and $box.SelectedItem) {
        $To = ([string]$box.SelectedItem).ToLower()
        $Chooser = $false
    } else { return }
}

if ($Uninstall) {
    Set-Menu $false
    Get-AppxPackage ZeeConvertAIO | Remove-AppxPackage
    [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($UninstallKey, $false)
    Remove-Item -LiteralPath $InstallDir -Recurse -Force -ErrorAction SilentlyContinue
    'ZeeConvert-AIO removed.'; return
}
if ($Install) {
    # Copy to a fixed folder so the menu survives the setup files being moved or deleted.
    $null = New-Item -ItemType Directory -Force $InstallDir
    $target = Join-Path $InstallDir 'ZeeConvert-AIO.ps1'
    if ($PSCommandPath -ne $target) {
        foreach ($f in 'ZeeConvert-AIO.ps1', 'ZeeConvert-AIO.ico', 'ZeeConvert-Shell.dll', 'ZeeConvert-AIO.exe') {
            $dst = Join-Path $InstallDir $f
            # Explorer keeps the menu DLL loaded; a loaded file can't be replaced but can be renamed aside.
            if (Test-Path $dst) { try { Remove-Item $dst -Force } catch { Rename-Item $dst "$f.$([guid]::NewGuid()).old" } }
            Copy-Item -LiteralPath (Join-Path $PSScriptRoot $f) $dst
        }
        Get-ChildItem $InstallDir -Include *.old, ZeeConvert-Explorer.dll -Recurse | Remove-Item -Force -ErrorAction SilentlyContinue
    }
    $k = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($UninstallKey)
    $k.SetValue('DisplayName', 'ZeeConvert-AIO'); $k.SetValue('DisplayIcon', $Icon); $k.SetValue('DisplayVersion', $Version)
    $k.SetValue('InstallLocation', $InstallDir); $k.SetValue('NoModify', 1); $k.SetValue('NoRepair', 1)
    $k.SetValue('UninstallString', "powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$target`" -Uninstall"); $k.Close()
    if (-not (Get-Command ffmpeg -ErrorAction SilentlyContinue) -and -not (Test-Path "$env:LOCALAPPDATA\Microsoft\WinGet\Links\ffmpeg.exe")) {
        winget install --id Gyan.FFmpeg -e --scope user --accept-package-agreements --accept-source-agreements --disable-interactivity
        if ($LASTEXITCODE) { throw "FFmpeg install failed with code $LASTEXITCODE." }
    }
    $null = Find-FFmpeg
    try { Add-MenuPackage; Set-Menu $false; 'ZeeConvert-AIO menu installed in the main right-click menu.' }
    catch { Set-Menu $true; "ZeeConvert-AIO menu installed under 'Show more options' ($($_.Exception.Message))." }
    return
}

try {
    if ($Quiet) {
        Write-Host "Converting $(Split-Path $Path -Leaf) to $($To.ToUpper())..."
        Write-Host "Saved: $(Invoke-Convert $Path $To.ToLower())"
    } else {
        $opts = $null
        $srcExt = [IO.Path]::GetExtension($Path).TrimStart('.').ToLower()
        # PowerPoint is left out: changing slide size would stretch the slides.
        if ($To -eq 'pdf' -and ((Test-Path -LiteralPath $Path -PathType Container) -or $srcExt -in $WordIn + $ExcelIn + $ImageIn)) {
            $opts = Show-PdfOptions $Path
            if (-not $opts) { return }
        }
        $null = Show-Convert $Path $To.ToLower() $opts
        try { Update-App } catch { }  # offline or GitHub down: try again tomorrow
    }
} catch {
    if ($Quiet) { throw }
    Add-Type -AssemblyName System.Windows.Forms
    $null = [Windows.Forms.MessageBox]::Show("Could not convert $(Split-Path $Path -Leaf) to $($To.ToUpper()).`n`n$($_.Exception.Message)", 'ZeeConvert-AIO', 'OK', 'Error')
    Exit-Now 1
}
Exit-Now 0
