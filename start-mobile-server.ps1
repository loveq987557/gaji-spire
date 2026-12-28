<#
.SYNOPSIS
    啟動《茄芷袋尖塔》手機網頁版（PWA）區域網路伺服器，讓 iPhone / Android 掃描 QR Code 即刻開玩！
.PARAMETER Port
    本機 HTTP 伺服器埠號，預設為 8088。
#>
param(
    [int]$Port = 8088
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$RootDir = $PSScriptRoot
$MobileEntry = Join-Path $RootDir "mobile-web\index.html"

if (-not (Test-Path $MobileEntry)) {
    Write-Host "[錯誤] 找不到 $MobileEntry，請確認此腳本位於 gaji-spire 根目錄。" -ForegroundColor Red
    exit 1
}

function Get-PreferredLanIPv4 {
    $candidates = @()
    try {
        $ifaces = [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces() |
            Where-Object {
                $_.OperationalStatus -eq [System.Net.NetworkInformation.OperationalStatus]::Up -and
                $_.NetworkInterfaceType -ne [System.Net.NetworkInformation.NetworkInterfaceType]::Loopback -and
                $_.Description -notmatch "Hyper-V|WSL|VirtualBox|VMware|vEthernet|Loopback|TAP|Tailscale"
            }
        foreach ($nic in $ifaces) {
            $props = $nic.GetIPProperties()
            $hasGateway = ($props.GatewayAddresses | Where-Object { $_.Address.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork }).Count -gt 0
            foreach ($uni in $props.UnicastAddresses) {
                if ($uni.Address.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork) {
                    $ip = $uni.Address.IPAddressToString
                    if ($ip -notmatch "^127\." -and $ip -notmatch "^169\.254\.") {
                        $score = 0
                        if ($hasGateway) { $score += 100 }
                        if ($ip -match "^192\.168\.") { $score += 50 }
                        elseif ($ip -match "^10\.") { $score += 30 }
                        elseif ($ip -match "^172\.(1[6-9]|2[0-9]|3[0-1])\.") { $score += 20 }
                        $candidates += [PSCustomObject]@{ IP = $ip; Score = $score }
                    }
                }
            }
        }
    } catch {
        # 略過列舉例外，改用 fallback
    }

    if ($candidates.Count -gt 0) {
        return ($candidates | Sort-Object Score -Descending | Select-Object -First 1).IP
    }
    return "127.0.0.1"
}

function Show-QrCode {
    param([string]$Url, [string]$PythonCmd)
    if ([string]::IsNullOrWhiteSpace($PythonCmd)) { return }

    # 內建免安裝套件的純 Python QR Code（支援 Version 2~4 Byte Mode EC-L，長度最高 78 字元）
    $qrScript = @'
import sys

def print_qr(text):
    try:
        import qrcode
        qr = qrcode.QRCode(border=2)
        qr.add_data(text)
        qr.make(fit=True)
        m = qr.get_matrix()
        render_matrix(m)
        return
    except Exception:
        pass

    try:
        m = encode_qr_pure(text.encode("utf-8"))
        render_matrix(m)
    except Exception:
        print("  (請直接於手機瀏覽器輸入上方網址即可遊玩)")

def render_matrix(m):
    pad = 2
    n = len(m)
    full = [[False]*(n+2*pad) for _ in range(n+2*pad)]
    for r in range(n):
        for c in range(n):
            full[r+pad][c+pad] = bool(m[r][c])
    h = len(full)
    w = len(full[0])
    # 使用全寬字元方塊確保 Windows 終端機等比掃描成功率高
    for r in range(0, h, 2):
        line = ["  "]
        for c in range(w):
            top = full[r][c]
            bot = full[r+1][c] if r + 1 < h else False
            if top and bot:
                line.append("\u2588")
            elif top and not bot:
                line.append("\u2580")
            elif not top and bot:
                line.append("\u2584")
            else:
                line.append(" ")
        print("".join(line))

# 純 Python QR Code 編碼器（Version 2/3/4, EC Level L, Byte Mode）
def gf_mul(a, b):
    res = 0
    for _ in range(8):
        if b & 1:
            res ^= a
        hi = a & 0x80
        a = (a << 1) & 0xFF
        if hi:
            a ^= 0x1D
        b >>= 1
    return res

def rs_gen_poly(deg):
    poly = [1]
    for i in range(deg):
        nxt = [0] * (len(poly) + 1)
        root = 1
        for _ in range(i):
            root = gf_mul(root, 2)
        for j, coeff in enumerate(poly):
            nxt[j] ^= coeff
            nxt[j + 1] ^= gf_mul(coeff, root)
        poly = nxt
    return poly

def rs_encode(data, ec_len):
    gen = rs_gen_poly(ec_len)
    rem = [0] * ec_len
    for b in data:
        factor = b ^ rem[0]
        rem = rem[1:] + [0]
        for j in range(ec_len):
            rem[j] ^= gf_mul(gen[j + 1], factor)
    return rem

def encode_qr_pure(data_bytes):
    # (version, size, total_data_bytes, ec_bytes, align_pos)
    specs = [
        (2, 25, 34, 10, [6, 18]),
        (3, 29, 55, 15, [6, 22]),
        (4, 33, 80, 20, [6, 26]),
    ]
    chosen = None
    for sp in specs:
        if len(data_bytes) + 2 <= sp[2]:
            chosen = sp
            break
    if chosen is None:
        raise ValueError("URL too long")
    ver, size, data_cap, ec_len, aligns = chosen

    bits = []
    def push_bits(val, nbits):
        for i in range(nbits - 1, -1, -1):
            bits.append((val >> i) & 1)

    push_bits(0b0100, 4)  # Byte mode
    push_bits(len(data_bytes), 8)
    for b in data_bytes:
        push_bits(b, 8)
    for _ in range(min(4, data_cap * 8 - len(bits))):
        bits.append(0)
    while len(bits) % 8 != 0:
        bits.append(0)
    codewords = []
    for i in range(0, len(bits), 8):
        v = 0
        for b in bits[i:i+8]:
            v = (v << 1) | b
        codewords.append(v)
    pad_bytes = [0xEC, 0x11]
    pi = 0
    while len(codewords) < data_cap:
        codewords.append(pad_bytes[pi % 2])
        pi += 1

    all_cw = codewords + rs_encode(codewords, ec_len)
    mat = [[None]*size for _ in range(size)]
    reserved = [[False]*size for _ in range(size)]

    def set_fn(r, c, val):
        if 0 <= r < size and 0 <= c < size:
            mat[r][c] = bool(val)
            reserved[r][c] = True

    def place_finder(r0, c0):
        for dr in range(-1, 8):
            for dc in range(-1, 8):
                r, c = r0 + dr, c0 + dc
                if 0 <= r < size and 0 <= c < size:
                    in_outer = 0 <= dr <= 6 and 0 <= dc <= 6
                    on_border = dr in (0, 6) or dc in (0, 6)
                    in_core = 2 <= dr <= 4 and 2 <= dc <= 4
                    set_fn(r, c, in_outer and (on_border or in_core))

    place_finder(0, 0)
    place_finder(0, size - 7)
    place_finder(size - 7, 0)

    for i in range(8, size - 8):
        set_fn(6, i, i % 2 == 0)
        set_fn(i, 6, i % 2 == 0)

    # Alignment pattern
    ar, ac = aligns[1], aligns[1]
    for dr in range(-2, 3):
        for dc in range(-2, 3):
            dist = max(abs(dr), abs(dc))
            set_fn(ar + dr, ac + dc, dist != 1)

    # Dark module & reserve format info
    set_fn(4 * ver + 9, 8, True)
    for i in range(9):
        if not reserved[8][i]: reserved[8][i] = True
        if not reserved[i][8]: reserved[i][8] = True
    for i in range(8):
        reserved[8][size - 1 - i] = True
        reserved[size - 1 - i][8] = True

    # Place data bits
    data_bits = []
    for cw in all_cw:
        for i in range(7, -1, -1):
            data_bits.append((cw >> i) & 1)

    bi = 0
    up = True
    col = size - 1
    while col > 0:
        if col == 6:
            col -= 1
        rows = range(size - 1, -1, -1) if up else range(size)
        for r in rows:
            for dc in (0, -1):
                c = col + dc
                if not reserved[r][c]:
                    bit = data_bits[bi] if bi < len(data_bits) else 0
                    bi += 1
                    # Mask pattern 0: (r + c) % 2 == 0
                    if (r + c) % 2 == 0:
                        bit ^= 1
                    mat[r][c] = bool(bit)
        up = not up
        col -= 2

    # Format info for EC Level L (01) + Mask 0 (000) -> 0b01000 -> BCH + mask = 0x77C4
    fmt = 0x77C4
    fmt_bits = [(fmt >> i) & 1 for i in range(14, -1, -1)]
    coords1 = [(8,0),(8,1),(8,2),(8,3),(8,4),(8,5),(8,7),(8,8),(7,8),(5,8),(4,8),(3,8),(2,8),(1,8),(0,8)]
    coords2 = [(size-1,8),(size-2,8),(size-3,8),(size-4,8),(size-5,8),(size-6,8),(size-7,8),
               (8,size-8),(8,size-7),(8,size-6),(8,size-5),(8,size-4),(8,size-3),(8,size-2),(8,size-1)]
    for i in range(15):
        r1, c1 = coords1[i]
        r2, c2 = coords2[i]
        mat[r1][c1] = bool(fmt_bits[i])
        mat[r2][c2] = bool(fmt_bits[i])
    return mat

if __name__ == "__main__":
    print_qr(sys.argv[1])
'@
    & $PythonCmd -c $qrScript $Url
}

# 偵測可用執行環境（優先 Python，其次 Node.js）
$PythonExe = $null
foreach ($cmd in @("python", "python3", "py")) {
    $found = Get-Command $cmd -ErrorAction SilentlyContinue
    if ($found) {
        $PythonExe = $cmd
        break
    }
}
$NodeExe = $null
if (-not $PythonExe) {
    $foundNode = Get-Command "node" -ErrorAction SilentlyContinue
    if ($foundNode) { $NodeExe = "node" }
}

if (-not $PythonExe -and -not $NodeExe) {
    Write-Host "[錯誤] 找不到 Python 或 Node.js，請先安裝任一套件後再執行。" -ForegroundColor Red
    exit 1
}

$LanIp = Get-PreferredLanIPv4
$LanUrl = "http://${LanIp}:${Port}/mobile-web/"
$LocalUrl = "http://127.0.0.1:${Port}/mobile-web/"

Write-Host ""
Write-Host "============================================================" -ForegroundColor Yellow
Write-Host "   《茄芷袋尖塔》手機網頁版（PWA）區域網路伺服器" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Yellow
Write-Host ""
Write-Host "  手機連線網址（請確保手機與電腦連上同一個 Wi-Fi）：" -ForegroundColor Green
Write-Host "  >>>  $LanUrl  <<<" -ForegroundColor White
Write-Host "  本機測試網址：$LocalUrl" -ForegroundColor DarkGray
Write-Host ""

if ($PythonExe) {
    Write-Host "  📱 用手機相機掃描下方 QR Code 即可直接開玩：" -ForegroundColor Yellow
    Write-Host ""
    Show-QrCode -Url $LanUrl -PythonCmd $PythonExe
    Write-Host ""
}

Write-Host "  💡 iPhone（Safari）加入主畫面全螢幕遊玩：" -ForegroundColor Cyan
Write-Host "     開啟網址 → 點底部「分享」→「加入主畫面」→ 從桌面啟動！"
Write-Host "  💡 Android（Chrome）加入主畫面全螢幕遊玩：" -ForegroundColor Cyan
Write-Host "     開啟網址 → 點右上角選單 →「安裝應用程式／加到主畫面」！"
Write-Host ""
Write-Host "  ⚠ 若手機無法連線，請確認 Windows 防火牆允許此埠號 ($Port) 通過區域網路。" -ForegroundColor DarkYellow
Write-Host "  按 Ctrl + C 可隨時關閉伺服器。" -ForegroundColor Gray
Write-Host "============================================================" -ForegroundColor Yellow
Write-Host ""

if ($PythonExe) {
    if ($PythonExe -eq "py") {
        & py -3 -m http.server $Port --bind 0.0.0.0 --directory $RootDir
    } else {
        & $PythonExe -m http.server $Port --bind 0.0.0.0 --directory $RootDir
    }
} else {
    $nodeServer = @'
const http = require("http");
const fs = require("fs");
const path = require("path");
const root = process.argv[1];
const port = Number(process.argv[2]) || 8088;
const mime = {
  ".html": "text/html; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png",
  ".ico": "image/x-icon"
};
http.createServer((req, res) => {
  const urlPath = decodeURIComponent((req.url || "/").split("?")[0]);
  let filePath = path.join(root, urlPath === "/" ? "mobile-web/index.html" : urlPath);
  if (fs.existsSync(filePath) && fs.statSync(filePath).isDirectory()) {
    filePath = path.join(filePath, "index.html");
  }
  if (!filePath.startsWith(root) || !fs.existsSync(filePath)) {
    res.writeHead(404);
    res.end("Not Found");
    return;
  }
  const ext = path.extname(filePath).toLowerCase();
  res.writeHead(200, { "Content-Type": mime[ext] || "application/octet-stream" });
  fs.createReadStream(filePath).pipe(res);
}).listen(port, "0.0.0.0", () => {
  console.log("Server listening on http://0.0.0.0:" + port);
});
'@
    & $NodeExe -e $nodeServer $RootDir $Port
}
