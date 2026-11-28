# Builds ZeeConvert-AIO-Setup.exe. Needs Visual Studio (C++) and the Windows 10/11 SDK.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$work = Join-Path $env:TEMP ("ZeeConvert-build-" + [guid]::NewGuid())
$null = New-Item -ItemType Directory "$work\obj", "$work\pkg"
$Publisher = 'CN=ZeeConvert-AIO'   # must match the signing certificate's subject
$Clsid = '41C4AF67-6D69-4C6F-879B-6F6E37A9D7D1'
. "$root\ZeeConvert-AIO.ps1"       # for the supported extension lists

# 1. Native menu handler and the placeholder exe the package must name.
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw 'Visual Studio with C++ tools is required.' }
@"
@call "$vs\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
cl /nologo /O2 /MT /EHsc /LD /Fo"$work/obj/" "$root\shell.cpp" /Fe"$root\ZeeConvert-Shell.dll" /link /IMPLIB:"$work\obj\shell.lib" || exit /b 1
cl /nologo /O2 /MT /Fo"$work/obj/" "$root\stub.cpp" /Fe"$root\ZeeConvert-AIO.exe" /link /SUBSYSTEM:WINDOWS || exit /b 1
"@ | Set-Content -Encoding ASCII "$work\cl.bat"
cmd /c "$work\cl.bat"
if ($LASTEXITCODE) { throw "C++ compile failed with code $LASTEXITCODE." }

# 2. Sparse app package: puts the item in Windows 11's main right-click menu.
# Every supported file type, plus folders (their images become a PDF).
$types = (@($WordIn + $ExcelIn + $PptIn + $VideoIn + $AudioIn + $ImageIn | Sort-Object -Unique | ForEach-Object { ".$_" }) + 'Directory' | ForEach-Object {
    "            <desktop5:ItemType Type=`"$_`"><desktop5:Verb Id=`"ZeeConvert`" Clsid=`"$Clsid`"/></desktop5:ItemType>" }) -join "`r`n"
# Rises with every build so Windows accepts it as an update; [int] drops leading zeros, which Windows rejects.
$now = Get-Date
$version = '{0}.{1}.{2}.0' -f [int]$now.ToString('yy'), [int]$now.ToString('MMdd'), [int]$now.ToString('HHmm')
@"
<?xml version="1.0" encoding="utf-8"?>
<Package xmlns="http://schemas.microsoft.com/appx/manifest/foundation/windows10"
  xmlns:uap="http://schemas.microsoft.com/appx/manifest/uap/windows10"
  xmlns:uap10="http://schemas.microsoft.com/appx/manifest/uap/windows10/10"
  xmlns:desktop4="http://schemas.microsoft.com/appx/manifest/desktop/windows10/4"
  xmlns:desktop5="http://schemas.microsoft.com/appx/manifest/desktop/windows10/5"
  xmlns:com="http://schemas.microsoft.com/appx/manifest/com/windows10"
  xmlns:rescap="http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities"
  IgnorableNamespaces="uap uap10 desktop4 desktop5 com rescap">
  <Identity Name="ZeeConvertAIO" Publisher="$Publisher" Version="$version" ProcessorArchitecture="x64"/>
  <Properties>
    <DisplayName>ZeeConvert-AIO</DisplayName>
    <PublisherDisplayName>ZeeConvert-AIO</PublisherDisplayName>
    <Logo>logo.png</Logo>
    <uap10:AllowExternalContent>true</uap10:AllowExternalContent>
  </Properties>
  <Resources><Resource Language="en-us"/></Resources>
  <Dependencies><TargetDeviceFamily Name="Windows.Desktop" MinVersion="10.0.19041.0" MaxVersionTested="10.0.26100.0"/></Dependencies>
  <Capabilities><rescap:Capability Name="runFullTrust"/></Capabilities>
  <Applications>
    <Application Id="ZeeConvert" Executable="ZeeConvert-AIO.exe" uap10:TrustLevel="mediumIL" uap10:RuntimeBehavior="win32App">
      <uap:VisualElements AppListEntry="none" DisplayName="ZeeConvert-AIO" Description="ZeeConvert-AIO file converter"
        BackgroundColor="transparent" Square150x150Logo="logo.png" Square44x44Logo="logo.png"/>
      <Extensions>
        <desktop4:Extension Category="windows.fileExplorerContextMenus">
          <desktop4:FileExplorerContextMenus>
$types
          </desktop4:FileExplorerContextMenus>
        </desktop4:Extension>
        <com:Extension Category="windows.comServer">
          <com:ComServer>
            <com:SurrogateServer DisplayName="ZeeConvert-AIO menu">
              <com:Class Id="$Clsid" Path="ZeeConvert-Shell.dll" ThreadingModel="STA"/>
            </com:SurrogateServer>
          </com:ComServer>
        </com:Extension>
      </Extensions>
    </Application>
  </Applications>
</Package>
"@ | Set-Content -Encoding UTF8 "$work\pkg\AppxManifest.xml"
Copy-Item "$root\logo.png" "$work\pkg\logo.png"
$sdk = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\*\x64\makeappx.exe" | Sort-Object FullName | Select-Object -Last 1
if (-not $sdk) { throw 'The Windows SDK (makeappx.exe) is required.' }
$msix = Join-Path $root 'ZeeConvert-AIO.msix'
& $sdk.FullName pack /o /nv /d "$work\pkg" /p $msix | Out-Null
if ($LASTEXITCODE) { throw "makeappx failed with code $LASTEXITCODE." }

# 3. Sign it. The certificate stays in this user's store; only its public part ships.
# CI passes the same certificate as a base64 PFX, so updates keep the signer users already trust.
if ($env:SIGNING_PFX) {
    $pfx = Join-Path $work 'sign.pfx'; [IO.File]::WriteAllBytes($pfx, [Convert]::FromBase64String($env:SIGNING_PFX))
    $null = Import-PfxCertificate $pfx -CertStoreLocation Cert:\CurrentUser\My -Password (ConvertTo-SecureString $env:SIGNING_PFX_PASSWORD -AsPlainText -Force)
    Remove-Item $pfx
}
$cert = Get-ChildItem Cert:\CurrentUser\My -CodeSigningCert | Where-Object { $_.Subject -eq $Publisher -and $_.NotAfter -gt (Get-Date) } | Select-Object -First 1
if (-not $cert) {
    $cert = New-SelfSignedCertificate -Type Custom -Subject $Publisher -FriendlyName 'ZeeConvert-AIO package signing' -KeyUsage DigitalSignature `
        -CertStoreLocation Cert:\CurrentUser\My -NotAfter (Get-Date).AddYears(10) -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}')
}
& (Join-Path $sdk.DirectoryName 'signtool.exe') sign /q /fd SHA256 /sha1 $cert.Thumbprint $msix
if ($LASTEXITCODE) { throw "signtool failed with code $LASTEXITCODE." }
$null = Export-Certificate -Cert $cert -FilePath (Join-Path $root 'ZeeConvert-AIO.cer')

# 4. Setup exe with everything inside.
$files = 'ZeeConvert-AIO.ps1', 'ZeeConvert-AIO.ico', 'ZeeConvert-Shell.dll', 'ZeeConvert-AIO.exe', 'ZeeConvert-AIO.msix', 'ZeeConvert-AIO.cer'
$csc = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$exe = Join-Path $root 'ZeeConvert-AIO-Setup.exe'
& $csc /nologo /target:winexe /optimize "/out:$exe" "/win32icon:$root\ZeeConvert-AIO.ico" /r:System.Drawing.dll `
    ($files | ForEach-Object { "/resource:$root\$_,$_" }) "$root\installer.cs"
if ($LASTEXITCODE) { throw "Compile failed with code $LASTEXITCODE." }
Remove-Item $work -Recurse -Force
"Built $exe"
