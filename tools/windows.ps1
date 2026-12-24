# Builds dist/Leech.exe and dist/leech.com on Windows x64, and tests a scan, a frame and the window.
# Needs PowerShell 7, Blood, LLVM (clang, lld-link and llvm-rc) and the libraries of Visual Studio or its Build Tools.
# $Work gets the objects and the test folders. It is outside the checkout, because Blood reads everything in there.
param([string]$Work = '../leech-windows')
$ErrorActionPreference = 'Stop'
$ir = (New-Item -ItemType Directory -Force $Work).FullName
$dist = (New-Item -ItemType Directory -Force dist).FullName
$exe = Join-Path $dist Leech.exe
$com = Join-Path $dist leech.com
$blood = (Get-Command blood).Source
& $blood build leech.main --release --emit-ir --target x86_64-pc-windows-msvc -o $ir
if ($LASTEXITCODE) { throw 'blood build failed' }
llvm-rc /FO "$ir/leech.res" packaging/leech.rc
if ($LASTEXITCODE) { throw 'llvm-rc failed' }

# Blood's own script links one console program that needs the Visual C++ runtime. This links the same objects twice, with
# the runtime inside: Leech.exe opens no console, and a terminal prefers leech.com, waits for it and shows what it prints.
$script = Get-Content "$ir/bootstrap.ps1" -Raw
$link = '& $cc @linkFlags -o blood0.exe "@$rsp" blood0.res @sysLibs'
if (!$script.Contains($link)) { throw 'Unknown Blood link command' }
$script.Replace($link, @'
$linkFlags += '-Wl,/NODEFAULTLIB:msvcrt', '-Wl,/NODEFAULTLIB:libucrt'
        $linkFlags = $linkFlags -ne '-Wl,/NODEFAULTLIB:libcmt'
        $sysLibs = @($sysLibs -replace '^-lmsvcrt$', '-llibcmt' -replace '^-lvcruntime$', '-llibvcruntime')
        & $cc @linkFlags -o leech.com "@$rsp" leech.res @sysLibs '-Wl,/subsystem:console'
        if ($LASTEXITCODE -eq 0) { & $cc @linkFlags -o Leech.exe "@$rsp" leech.res @sysLibs '-Wl,/subsystem:windows,/entry:mainCRTStartup' }
'@.Trim()) | Set-Content "$ir/link.ps1"
& "$ir/link.ps1"
Copy-Item "$ir/Leech.exe", "$ir/leech.com", LICENSE, README.md, linux/fonts/OFL-*.txt $dist
$bloodHome = Split-Path (Split-Path $blood)
Copy-Item "$bloodHome/THIRD-PARTY-NOTICES.md", "$bloodHome/UNICODE-LICENSE.txt" $dist
Copy-Item "$bloodHome/LICENSE" "$dist/Blood-LICENSE.txt"

# What the program file has to carry, because a fresh Windows does not bring it.
Add-Type -Namespace Leech -Name Shell -MemberDefinition '[DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern uint ExtractIconExW(string file, int index, System.IntPtr large, System.IntPtr small, uint count);'
foreach ($program in $exe, $com) {
    $bytes = [IO.File]::ReadAllBytes($program)
    $text = [Text.Encoding]::Latin1.GetString($bytes)
    # 2 is a program with windows, 3 is one for a terminal.
    $kind = [BitConverter]::ToUInt16($bytes, [BitConverter]::ToInt32($bytes, 60) + 92)
    if ($kind -ne ($program -eq $exe ? 2 : 3)) { throw "$program is of the wrong kind: $kind" }
    if ($text -match 'VCRUNTIME\d|MSVCP\d') { throw "$program needs the Visual C++ runtime" }
    foreach ($word in 'PerMonitorV2', 'longPathAware', 'activeCodePage', '8e0f7a12-bfb3-4fe8-b9a5-48fd50a15a9a') { if (!$text.Contains($word)) { throw "$program has no $word in its manifest" } }
    if ((Get-Item $program).VersionInfo.ProductName -ne 'Leech') { throw "$program has no version information" }
}
if ([Leech.Shell]::ExtractIconExW($exe, -1, 0, 0, 0) -ne 1) { throw 'Leech.exe has no icon' }
if ("$(& $com --help)" -notmatch 'Usage: leech' -or $LASTEXITCODE) { throw 'leech.com does not print its help' }
if ("$(& $com report $dist)" -notmatch 'Leech deletes nothing here' -or $LASTEXITCODE) { throw 'leech.com report does not work' }

# Test a project path outside the protected AppData Temp. Include spaces, Unicode and a loop.
$sample = Join-Path $ir "LibraryClients test é $([guid]::NewGuid())"
$modules = (New-Item -Type Directory -Path "$sample/node_modules" -Force).FullName
[IO.File]::WriteAllText("$sample/package.json", '{}')
[IO.File]::WriteAllBytes("$modules/bundle.js", [byte[]]::new(2000000))
$null = New-Item -Type Directory -Force -Path "$sample/valid/target", "$sample/ordinary/target", "$sample/ordinary/Cargo.toml"
[IO.File]::WriteAllText("$sample/valid/Cargo.toml", '[package]')
# NTFS gives tiny files space in steps of 8 bytes.
[IO.File]::WriteAllText("$sample/valid/target/unit.o", '8 bytes.')
[IO.File]::WriteAllText("$sample/ordinary/target/unit.o", 'no')
New-Item -Type Junction -Path "$sample/loop" -Target $sample | Out-Null
function Invoke-LeechTest([string]$Arguments, [string]$OutputPath) {
    $process = Start-Process $exe -ArgumentList "`"$sample`" $Arguments" -PassThru -RedirectStandardOutput $OutputPath
    if (!$process.WaitForExit(60000)) { $process.Kill(); throw "Timeout for $Arguments" }
    if ($process.ExitCode -ne 0) { throw "Leech failed for $Arguments with exit code $($process.ExitCode)" }
}
Invoke-LeechTest '--time' "$ir/scan.txt"
$result = Get-Content "$ir/scan.txt" -Raw
Write-Host $result
if ($result -notmatch '^5 files,' -or $result -notmatch '2 items' -or $result -notmatch 'node_modules' -or $result -notmatch '(?m)^\s*8 B\t1\tRust builds\s*$') {
    throw 'Unexpected scan total or cleanup category'
}
$checkout = (New-Item -Type Directory -Path "$sample/feature").FullName
[IO.File]::WriteAllText("$checkout/.git", 'gitdir: C:\example\.git\worktrees\feature')
Invoke-LeechTest '--time' "$ir/worktree.txt"
if ((Get-Content "$ir/worktree.txt" -Raw) -notmatch '1 linked worktrees') { throw 'Worktree not recognized' }
# Cargo aliases belong to the containing directory, not to the volume or the scan root.
& {
    $sample = Join-Path $ir ("leech-cargo-case-" + [guid]::NewGuid())
    foreach ($row in @(@('canonical','Cargo.toml','target',8), @('manifest','CARGO.TOML','target',16),
                       @('output','Cargo.toml','TARGET',32), @('both','CaRgO.ToMl','TaRgEt',64),
                       @('directory','CARGO.TOML','target',128), @('not-manifest','Cargo.toml','TARGET',256))) {
        $project = Join-Path $sample $row[0]
        $target = (New-Item -ItemType Directory -Path "$project/$($row[2])" -Force).FullName
        if ($row[3] -ge 128) { $null = New-Item -ItemType Directory -Path "$project/$($row[1])" }
        else { [IO.File]::WriteAllText("$project/$($row[1])", '[package]') }
        [IO.File]::WriteAllBytes("$target/object", [byte[]]::new($row[3]))
    }
    if (![IO.File]::Exists("$sample/manifest/Cargo.toml") -or ![IO.Directory]::Exists("$sample/output/target")) { throw 'This smoke needs an ordinary case-insensitive directory' }
    Invoke-LeechTest '--time' "$ir/cargo-case.txt"
    if ((Get-Content "$ir/cargo-case.txt" -Raw) -notmatch '(?m)^\s*120 B\t4\tRust builds\s*$') { throw 'Cargo name case or manifest type changed the scan totals' }
}

# Use the software Direct3D adapter on runners without a physical GPU.
$env:BLOOD_UI_FORCE_WARP = '1'
[IO.File]::WriteAllBytes("$sample/video.bin", [byte[]]::new(3000000))
Invoke-LeechTest '--render 2 2.03 10 120' "$ir/frame.bgra"
if ((Get-Item "$ir/frame.bgra").Length -lt 1440*900*4) { throw 'Missing offscreen frame' }

$app = Start-Process $exe -ArgumentList "`"$sample`"" -PassThru
try {
    if (!$app.WaitForInputIdle(30000)) { throw 'The window did not initialize' }
    $app.Refresh()
    if (!$app.MainWindowHandle -or !$app.Responding) { throw 'Missing or unresponsive window' }
    Write-Host "Window ready: $($app.MainWindowTitle)"
    if (!$app.CloseMainWindow() -or !$app.WaitForExit(15000) -or $app.ExitCode -ne 0) {
        throw 'The window did not close normally'
    }
} finally {
    if (!$app.HasExited) { $app.Kill() }
}
# An NTFS filename can contain a UTF-16 code unit that cannot be displayed as UTF-8.
[IO.File]::WriteAllBytes([IO.Path]::Combine($sample, "omitted-$([char]0xD800)"), [byte[]]::new(1))
Invoke-LeechTest '--time' "$ir/partial.txt"
if ((Get-Content "$ir/partial.txt" -Raw) -notmatch '\b1 private,') { throw 'A skipped filename must mark its folder incomplete' }

# Match the reported Rust project from the parent and from the project itself.
$parent = Join-Path $ir "roots-$([guid]::NewGuid())"
$project = Join-Path $parent 'LibraryClients'
$null = New-Item -ItemType Directory -Path "$project/target", "$project/.git" -Force
[IO.File]::WriteAllText("$project/Cargo.toml", '')
[IO.File]::WriteAllBytes("$project/target/build", [byte[]]::new(65536))
foreach ($sample in @($parent, $project)) {
    Invoke-LeechTest '--time' "$ir/rust.txt"
    if ((Get-Content "$ir/rust.txt" -Raw) -notmatch 'Rust builds') { throw "Missing Rust build under $sample" }
}

# A bare Git repository must not qualify as a project root.
$sample = Join-Path $ir "LibraryClients-bare-$([guid]::NewGuid())"
$null = New-Item -ItemType Directory -Path "$sample/refs", "$sample/objects", "$sample/target" -Force
[IO.File]::WriteAllText("$sample/HEAD", 'ref: refs/heads/main')
[IO.File]::WriteAllText("$sample/Cargo.toml", '')
[IO.File]::WriteAllText("$sample/target/file", 'x')
Invoke-LeechTest '--time' "$ir/bare.txt"
if ((Get-Content "$ir/bare.txt" -Raw) -notmatch '^3 files, [^\r\n]*0 B bloat in 0 items') { throw 'Expected a protected bare repository' }

# A protected ancestor must still block a direct scan, even with different casing.
foreach ($path in @('AppData/LibraryClients', 'aPpDaTa/libraryClients', 'lIBRary/client', 'Example.APP/client')) {
    $sample = Join-Path $ir "guard-$([guid]::NewGuid())/$path"
    $null = New-Item -ItemType Directory -Path "$sample/node_modules" -Force
    [IO.File]::WriteAllText("$sample/package.json", '{}')
    [IO.File]::WriteAllText("$sample/node_modules/file.js", 'x')
    Invoke-LeechTest '--time' "$ir/protected.txt"
    if ((Get-Content "$ir/protected.txt" -Raw) -notmatch '^2 files, [^\r\n]*0 B bloat in 0 items') { throw "Expected a protected root under $sample" }
}

# A file is not a scan root. Reject it without printing an empty scan report.
$fileRoot = Join-Path $modules 'bundle.js'
$bad = Start-Process $exe -ArgumentList "`"$fileRoot`" --time" -WindowStyle Hidden -PassThru -RedirectStandardOutput "$ir/file-root.out" -RedirectStandardError "$ir/file-root.err"
if (!$bad.WaitForExit(30000)) { $bad.Kill(); throw 'Timed out rejecting a file root' }
if ($bad.ExitCode -ne 1 -or (Get-Item "$ir/file-root.out").Length -ne 0 -or
    [IO.File]::ReadAllText("$ir/file-root.err").Trim() -cne "leech: $fileRoot is not a folder") { throw 'Expected a file-root argument error' }
