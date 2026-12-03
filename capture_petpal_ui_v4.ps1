param(
    [string]$BaseUrl = "http://127.0.0.1:8080",
    [string]$OutputDir = ".\petpal_ui_export",
    [int]$WaitSeconds = 12
)

$ErrorActionPreference = "Stop"

function Quote-Argument([string]$Value) {
    return '"' + $Value.Replace('"', '\"') + '"'
}

function Send-CdpCommand {
    param(
        [Parameter(Mandatory = $true)][string]$Method,
        [hashtable]$Params = @{}
    )

    $script:CdpNextId++
    $commandId = $script:CdpNextId
    $payload = @{ id = $commandId; method = $Method; params = $Params } | ConvertTo-Json -Depth 20 -Compress
    $sendBytes = [System.Text.Encoding]::UTF8.GetBytes($payload)
    $sendSegment = New-Object 'System.ArraySegment[byte]' -ArgumentList (,$sendBytes)
    $script:CdpSocket.SendAsync(
        $sendSegment,
        [System.Net.WebSockets.WebSocketMessageType]::Text,
        $true,
        [System.Threading.CancellationToken]::None
    ).GetAwaiter().GetResult() | Out-Null

    while ($true) {
        $buffer = New-Object byte[] 65536
        $memory = New-Object System.IO.MemoryStream
        do {
            $receiveSegment = New-Object 'System.ArraySegment[byte]' -ArgumentList (,$buffer)
            $received = $script:CdpSocket.ReceiveAsync(
                $receiveSegment,
                [System.Threading.CancellationToken]::None
            ).GetAwaiter().GetResult()

            if ($received.MessageType -eq [System.Net.WebSockets.WebSocketMessageType]::Close) {
                throw "Koneksi Chrome DevTools terputus."
            }
            if ($received.Count -gt 0) {
                $memory.Write($buffer, 0, $received.Count)
            }
        } while (-not $received.EndOfMessage)

        $responseText = [System.Text.Encoding]::UTF8.GetString($memory.ToArray())
        $memory.Dispose()
        $response = $responseText | ConvertFrom-Json

        # Ignore asynchronous DevTools events; return only this command's reply.
        if ($null -ne $response.id -and [int]$response.id -eq $commandId) {
            if ($response.error) {
                throw "Chrome DevTools error ($Method): $($response.error.message)"
            }
            return $response.result
        }
    }
}

function Get-PngDimensions([string]$Path) {
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -lt 24) { return $null }
    $width = ([int]$bytes[16] -shl 24) -bor ([int]$bytes[17] -shl 16) -bor ([int]$bytes[18] -shl 8) -bor [int]$bytes[19]
    $height = ([int]$bytes[20] -shl 24) -bor ([int]$bytes[21] -shl 16) -bor ([int]$bytes[22] -shl 8) -bor [int]$bytes[23]
    return "${width}x${height}"
}

# Locate Google Chrome.
$chromeCandidates = @(
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
    "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe"
)
$chromeCommand = Get-Command chrome.exe -ErrorAction SilentlyContinue
$chromePath = $null
if ($chromeCommand) {
    $chromePath = $chromeCommand.Source
} else {
    foreach ($candidate in $chromeCandidates) {
        if (Test-Path -LiteralPath $candidate) { $chromePath = $candidate; break }
    }
}
if (-not $chromePath) { throw "Google Chrome tidak ditemukan." }

# Confirm the Flutter web-server is available.
try {
    $null = Invoke-WebRequest -Uri $BaseUrl -UseBasicParsing -TimeoutSec 8
} catch {
    throw "Flutter web-server belum dapat diakses di $BaseUrl. Jalankan dulu: flutter run -d web-server --web-port 8080 -t lib/ui_export_main.dart"
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$resolvedOutput = (Resolve-Path -LiteralPath $OutputDir).Path

$pages = @(
    @{ Name = "01-login"; Screen = "login" },
    @{ Name = "02-signup"; Screen = "signup" },
    @{ Name = "03-admin-login"; Screen = "admin-login" },
    @{ Name = "04-home"; Screen = "tab-home" },
    @{ Name = "05-pet-profile"; Screen = "tab-pets" },
    @{ Name = "06-nearby-vets-map"; Screen = "tab-map" },
    @{ Name = "07-reminders"; Screen = "tab-reminders" },
    @{ Name = "08-health-records"; Screen = "tab-health" },
    @{ Name = "09-articles"; Screen = "tab-articles" },
    @{ Name = "10-health-tracker"; Screen = "health-tracker" },
    @{ Name = "11-edit-pet"; Screen = "edit-pet" },
    @{ Name = "12-edit-reminder"; Screen = "edit-reminder" },
    @{ Name = "13-admin-articles"; Screen = "admin-articles" },
    @{ Name = "14-admin-article-edit"; Screen = "admin-article-edit" }
)

# Use a fresh visible Chrome profile and Chrome DevTools Protocol.
# A visible browser keeps the normal GPU/WebGL rendering path active.
$debugPort = Get-Random -Minimum 9340 -Maximum 9440
$profilePath = Join-Path $env:TEMP ("petpal-ui-cdp-" + [guid]::NewGuid().ToString("N"))
$chromeProcess = $null
$script:CdpSocket = $null
$script:CdpNextId = 0
$successCount = 0
$failedPages = @()

try {
    $chromeArgs = @(
        # Use a normal visible Chrome window. Flutter Web may fail to paint
        # in headless mode when the machine's GPU/WebGL setup is unavailable.
        "--no-first-run",
        "--no-default-browser-check",
        "--disable-extensions",
        "--enable-unsafe-swiftshader",
        "--window-size=412,915",
        "--remote-allow-origins=*",
        "--remote-debugging-address=127.0.0.1",
        "--remote-debugging-port=$debugPort",
        "--user-data-dir=$profilePath",
        "about:blank"
    )
    $argumentLine = ($chromeArgs | ForEach-Object { Quote-Argument $_ }) -join " "
    $chromeProcess = Start-Process -FilePath $chromePath -ArgumentList $argumentLine -PassThru -WindowStyle Normal

    Write-Host "Menyiapkan Chrome biasa (mode tampak) + DevTools..." -ForegroundColor Cyan
    $versionInfo = $null
    for ($attempt = 0; $attempt -lt 40; $attempt++) {
        Start-Sleep -Milliseconds 500
        try {
            $versionInfo = Invoke-RestMethod -Uri "http://127.0.0.1:$debugPort/json/version" -TimeoutSec 2
            if ($versionInfo.webSocketDebuggerUrl) { break }
        } catch { }
    }
    if (-not $versionInfo -or -not $versionInfo.webSocketDebuggerUrl) {
        throw "Chrome DevTools tidak merespons. Pastikan tidak ada proses Chrome ekspor yang tertinggal, lalu coba lagi."
    }

    $targets = Invoke-RestMethod -Uri "http://127.0.0.1:$debugPort/json/list" -TimeoutSec 5
    $pageTarget = $targets | Where-Object { $_.type -eq "page" } | Select-Object -First 1
    if (-not $pageTarget -or -not $pageTarget.webSocketDebuggerUrl) {
        throw "Tab Chrome untuk ekspor tidak ditemukan."
    }

    $script:CdpSocket = New-Object System.Net.WebSockets.ClientWebSocket
    $script:CdpSocket.ConnectAsync(
        [Uri]$pageTarget.webSocketDebuggerUrl,
        [System.Threading.CancellationToken]::None
    ).GetAwaiter().GetResult()

    Send-CdpCommand -Method "Page.enable" | Out-Null
    Send-CdpCommand -Method "Runtime.enable" | Out-Null
    Send-CdpCommand -Method "Emulation.setDeviceMetricsOverride" -Params @{
        width = 412; height = 915; deviceScaleFactor = 1; mobile = $true
    } | Out-Null
    Send-CdpCommand -Method "Emulation.setTouchEmulationEnabled" -Params @{
        enabled = $true; maxTouchPoints = 1
    } | Out-Null

    Write-Host "PetPal UI export dimulai..." -ForegroundColor Cyan
    Write-Host "Chrome : $chromePath"
    Write-Host "URL    : $BaseUrl"
    Write-Host "Output : $resolvedOutput"
    Write-Host "Ukuran : 412 x 915 px"
    Write-Host "Metode : Chrome biasa + DevTools (GPU/WebGL aktif)"
    Write-Host ""

    foreach ($page in $pages) {
        $imagePath = Join-Path $resolvedOutput ($page.Name + ".png")
        $url = "$BaseUrl/?screen=$($page.Screen)"
        Write-Host ("Mengambil: " + $page.Name) -ForegroundColor Yellow

        if (Test-Path -LiteralPath $imagePath) {
            Remove-Item -LiteralPath $imagePath -Force
        }

        Send-CdpCommand -Method "Page.navigate" -Params @{ url = $url } | Out-Null

        # Wait for the app to boot and paint. Inspect both current and newer
        # Flutter Web DOM markers; do not rely on canvas alone.
        Start-Sleep -Seconds $WaitSeconds
        $state = Send-CdpCommand -Method "Runtime.evaluate" -Params @{
            expression = @"
JSON.stringify((() => {
  const tags = Array.from(document.querySelectorAll('*')).map(e => e.tagName.toLowerCase());
  const flutterTags = tags.filter(t => t.includes('flutter') || t.startsWith('flt-'));
  return {
    ready: document.readyState,
    title: document.title,
    url: location.href,
    bodyText: (document.body?.innerText || '').slice(0, 260),
    bodyChildren: document.body?.children.length || 0,
    flutterTags: [...new Set(flutterTags)].slice(0, 20),
    flutterView: !!document.querySelector('flutter-view'),
    glassPane: !!document.querySelector('flt-glass-pane'),
    canvas: document.querySelectorAll('canvas').length,
    viewport: `${innerWidth}x${innerHeight}`
  };
})())
"@
            returnByValue = $true
        }
        if ($state.result.value) {
            Write-Host ("  Browser: " + $state.result.value) -ForegroundColor DarkGray
        }

        $capture = Send-CdpCommand -Method "Page.captureScreenshot" -Params @{
            format = "png"; fromSurface = $true; captureBeyondViewport = $false
        }
        $pngBytes = [Convert]::FromBase64String($capture.data)
        [System.IO.File]::WriteAllBytes($imagePath, $pngBytes)

        $fileInfo = Get-Item -LiteralPath $imagePath
        $dimensions = Get-PngDimensions -Path $imagePath
        if ($fileInfo.Length -lt 5000) {
            Write-Host ("  PERLU CEK - file hanya " + $fileInfo.Length + " bytes; kemungkinan Flutter belum selesai render.") -ForegroundColor Red
            $failedPages += $page.Name
            if ($page.Name -eq "01-login") {
                throw "Screenshot Login masih terlalu kecil/kosong. Proses dihentikan. Cek Chrome yang terbuka dan kirim 01-login.png serta output Browser di atas."
            }
        } else {
            Write-Host ("  OK - " + [math]::Round($fileInfo.Length / 1KB, 1) + " KB, " + $dimensions) -ForegroundColor Green
            $successCount++
        }
    }

    Write-Host ""
    Write-Host "Selesai: $successCount dari $($pages.Count) halaman berhasil." -ForegroundColor Cyan
    Write-Host "Folder hasil: $resolvedOutput"
    if ($failedPages.Count -gt 0) {
        Write-Host "Halaman perlu diperiksa: $($failedPages -join ', ')" -ForegroundColor Yellow
    }
}
finally {
    if ($script:CdpSocket) {
        try { $script:CdpSocket.CloseAsync([System.Net.WebSockets.WebSocketCloseStatus]::NormalClosure, "Done", [System.Threading.CancellationToken]::None).GetAwaiter().GetResult() } catch { }
        $script:CdpSocket.Dispose()
    }
    if ($chromeProcess -and -not $chromeProcess.HasExited) {
        Stop-Process -Id $chromeProcess.Id -Force -ErrorAction SilentlyContinue
    }
    if (Test-Path -LiteralPath $profilePath) {
        Remove-Item -LiteralPath $profilePath -Recurse -Force -ErrorAction SilentlyContinue
    }
}
