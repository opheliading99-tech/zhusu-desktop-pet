$ErrorActionPreference = 'SilentlyContinue'
$port = 8898
$root = $PSScriptRoot
$py = 'C:\Users\86182\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe'

$aiKey = ''
$aiCfg = Join-Path $root 'ai_config.json'
if (Test-Path $aiCfg) {
    try { $aiKey = (Get-Content $aiCfg -Raw -Encoding UTF8 | ConvertFrom-Json).api_key } catch { $aiKey = '' }
}

$listener = New-Object System.Net.Sockets.TcpListener ([System.Net.IPAddress]::Loopback, $port)
$listener.Start()

function Send-Raw($stream, $status, $ct, $bytes) {
    $header = "HTTP/1.1 $status`r`nContent-Type: $ct`r`nContent-Length: $($bytes.Length)`r`nCache-Control: no-cache`r`nConnection: close`r`n`r`n"
    $hb = [System.Text.Encoding]::ASCII.GetBytes($header)
    $stream.Write($hb, 0, $hb.Length)
    $stream.Write($bytes, 0, $bytes.Length)
    $stream.Flush()
}

while ($true) {
    try {
        $client = $listener.AcceptTcpClient()
        $stream = $client.GetStream()
        $head = New-Object System.Collections.Generic.List[byte]
        while ($true) {
            $b = $stream.ReadByte()
            if ($b -lt 0) { break }
            $head.Add([byte]$b)
            $n = $head.Count
            if ($n -ge 4 -and $head[$n - 4] -eq 13 -and $head[$n - 3] -eq 10 -and $head[$n - 2] -eq 13 -and $head[$n - 1] -eq 10) { break }
        }
        if ($head.Count -eq 0) { $stream.Close(); $client.Close(); continue }
        $headText = [System.Text.Encoding]::ASCII.GetString($head.ToArray())
        $lines = $headText -split "`r`n"
        $reqLine = $lines[0]
        if ($reqLine -notmatch '^(\S+)\s+(\S+)') { $stream.Close(); $client.Close(); continue }
        $method = $matches[1]
        $rawPath = $matches[2]
        $path = [System.Uri]::UnescapeDataString($rawPath)
        if ($path -match '\?') { $path = $path.Split('?')[0] }
        $contentLength = 0
        for ($i = 1; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -match '^Content-Length:\s*(\d+)') { $contentLength = [int]$matches[1] }
        }
        $bodyBytes = New-Object byte[] 0
        if ($contentLength -gt 0) {
            $bodyBytes = New-Object byte[] $contentLength
            $read = 0
            while ($read -lt $contentLength) {
                $n = $stream.Read($bodyBytes, $read, $contentLength - $read)
                if ($n -le 0) { break }
                $read += $n
            }
        }
        if ($method -eq 'GET' -and $path -eq '/api/weather') {
            $city = 'Shanghai'
            if ($rawPath -match '[?&]city=([^&]+)') { $city = [System.Uri]::UnescapeDataString($matches[1]) }
            try {
                $wc = New-Object System.Net.WebClient
                $geoUrl = 'https://geocoding-api.open-meteo.com/v1/search?name=' + [System.Uri]::EscapeDataString($city) + '&count=1&language=zh&format=json'
                $gjson = [System.Text.Encoding]::UTF8.GetString($wc.DownloadData($geoUrl))
                $g = $gjson | ConvertFrom-Json
                $results = @($g.results)
                if ($results.Count -eq 0) { throw 'city not found' }
                $lat = $results[0].latitude
                $lon = $results[0].longitude
                $cityName = $results[0].name
                $wjson = [System.Text.Encoding]::UTF8.GetString($wc.DownloadData('https://api.open-meteo.com/v1/forecast?latitude=' + $lat + '&longitude=' + $lon + '&current_weather=true'))
                $w = $wjson | ConvertFrom-Json
                $out = @{
                    city = $cityName
                    temp = $w.current_weather.temperature
                    code = $w.current_weather.weathercode
                } | ConvertTo-Json
                Send-Raw $stream '200 OK' 'application/json; charset=utf-8' ([System.Text.Encoding]::UTF8.GetBytes($out))
            } catch {
                $out = @{ error = 'weather unavailable'; detail = $_.Exception.Message } | ConvertTo-Json
                Send-Raw $stream '200 OK' 'application/json; charset=utf-8' ([System.Text.Encoding]::UTF8.GetBytes($out))
            }
        }
        elseif ($method -eq 'POST' -and $path -eq '/api/tts') {
            $bodyText = [System.Text.Encoding]::UTF8.GetString($bodyBytes, 0, $bodyBytes.Length)
            $reqObj = $bodyText | ConvertFrom-Json
            $text = [string]$reqObj.text
            $voice = [string]$reqObj.voice
            if (-not $voice) { $voice = 'zh-CN-YunxiNeural' }
            $inFile = Join-Path $env:TEMP ('tts_in_' + [guid]::NewGuid().ToString('N') + '.txt')
            $outFile = Join-Path $env:TEMP ('tts_out_' + [guid]::NewGuid().ToString('N') + '.mp3')
            [System.IO.File]::WriteAllText($inFile, $text, (New-Object System.Text.UTF8Encoding($false)))
            $ttsOk = $false
            for ($attempt = 0; $attempt -lt 3 -and -not $ttsOk; $attempt++) {
                & $py (Join-Path $root 'tts_helper.py') $inFile $voice $outFile 2>&1 | Out-Null
                $sz = (Get-Item $outFile -ErrorAction SilentlyContinue).Length
                if ($sz -gt 1000) { $ttsOk = $true }
                Add-Content -Path (Join-Path $root 'tts_debug.log') -Value ("[{0}] attempt={1} exit={2} size={3}" -f (Get-Date -Format 'HH:mm:ss'), $attempt, $LASTEXITCODE, $sz)
                if (-not $ttsOk) { Start-Sleep -Milliseconds 600 }
            }
            if ($ttsOk) {
                $audio = [System.IO.File]::ReadAllBytes($outFile)
                Send-Raw $stream '200 OK' 'audio/mpeg' $audio
                Remove-Item $inFile, $outFile -Force -ErrorAction SilentlyContinue
            } else {
                $out = @{ error = 'tts failed' } | ConvertTo-Json
                Send-Raw $stream '500 Internal Server Error' 'application/json; charset=utf-8' ([System.Text.Encoding]::UTF8.GetBytes($out))
            }
        }
        elseif ($method -eq 'POST' -and $path -eq '/api/chat') {
            if (-not $aiKey) {
                $out = @{ reply = 'AI key not configured on server.' } | ConvertTo-Json
                Send-Raw $stream '200 OK' 'application/json; charset=utf-8' ([System.Text.Encoding]::UTF8.GetBytes($out))
            } else {
                $bodyText = [System.Text.Encoding]::UTF8.GetString($bodyBytes, 0, $bodyBytes.Length)
                $reqObj = $bodyText | ConvertFrom-Json
                $payload = @{
                    model      = 'deepseek-chat'
                    messages   = $reqObj.messages
                    max_tokens = 300
                } | ConvertTo-Json -Depth 10
                $wc = New-Object System.Net.WebClient
                $wc.Headers.Add('Content-Type', 'application/json')
                $wc.Headers.Add('Authorization', 'Bearer ' + $aiKey)
                $respBytes = $wc.UploadData('https://api.deepseek.com/chat/completions', 'POST', [System.Text.Encoding]::UTF8.GetBytes($payload))
                $respJson = [System.Text.Encoding]::UTF8.GetString($respBytes)
                $respObj = $respJson | ConvertFrom-Json
                $reply = $respObj.choices[0].message.content
                $out = @{ reply = $reply } | ConvertTo-Json
                Send-Raw $stream '200 OK' 'application/json; charset=utf-8' ([System.Text.Encoding]::UTF8.GetBytes($out))
            }
        }
        else {
            if ($path -eq '/' -or $path -eq '') { $path = '/index.html' }
            $rel = $path.TrimStart('/') -replace '/', '\'
            $file = Join-Path $root $rel
            if (Test-Path -LiteralPath $file) {
                $bytes = [System.IO.File]::ReadAllBytes($file)
            } else {
                $bytes = [System.Text.Encoding]::UTF8.GetBytes('404 Not Found')
            }
            $ext = [System.IO.Path]::GetExtension($file).ToLower()
            $ct = switch ($ext) {
                '.png'  { 'image/png' }
                '.jpg'  { 'image/jpeg' }
                '.gif'  { 'image/gif' }
                '.ico'  { 'image/x-icon' }
                '.css'  { 'text/css; charset=utf-8' }
                '.js'   { 'application/javascript; charset=utf-8' }
                default { 'text/html; charset=utf-8' }
            }
            $status = if (Test-Path -LiteralPath $file) { '200 OK' } else { '404 Not Found' }
            Send-Raw $stream $status $ct $bytes
        }
        $stream.Close()
        $client.Close()
    } catch {}
}
