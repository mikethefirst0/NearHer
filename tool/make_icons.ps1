# Generates NearHer web icons and the Windows .ico from the same geometry as
# android/app/src/main/res/drawable/nearher_mark.xml.
# Requires Windows PowerShell 5.1+ (System.Drawing).
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot

function New-NearHerBitmap([int]$size) {
  $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $scale = [single]($size / 108.0)
  $g.Clear([System.Drawing.ColorTranslator]::FromHtml('#922F57'))

  $arcPen = New-Object System.Drawing.Pen([System.Drawing.ColorTranslator]::FromHtml('#FCC1D3'), [single](5 * $scale))
  $arcPen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $arcPen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $rect = New-Object System.Drawing.RectangleF([single]((54 - 31) * $scale), [single]((54 - 31) * $scale), [single](62 * $scale), [single](62 * $scale))
  $g.DrawArc($arcPen, $rect, [single](-90), [single](295))

  function Pt([double]$x, [double]$y) {
    New-Object System.Drawing.PointF([single]($x * $scale), [single]($y * $scale))
  }
  $path = New-Object System.Drawing.Drawing2D.GraphicsPath
  $path.StartFigure()
  $a1 = Pt 54 73; $a2 = Pt 47 64; $a3 = Pt 34 59; $a4 = Pt 36 47
  $path.AddBezier($a1, $a2, $a3, $a4)
  $b1 = $a4; $b2 = Pt 38 39; $b3 = Pt 48 38; $b4 = Pt 54 46
  $path.AddBezier($b1, $b2, $b3, $b4)
  $c1 = $b4; $c2 = Pt 60 38; $c3 = Pt 70 39; $c4 = Pt 72 47
  $path.AddBezier($c1, $c2, $c3, $c4)
  $d1 = $c4; $d2 = Pt 74 59; $d3 = Pt 61 64; $d4 = Pt 54 73
  $path.AddBezier($d1, $d2, $d3, $d4)
  $path.CloseFigure()

  $cream = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml('#FFF8F5'))
  $g.FillPath($cream, $path)
  $g.FillEllipse($cream, [single]((37 - 5) * $scale), [single]((23 - 5) * $scale), [single](10 * $scale), [single](10 * $scale))
  $g.Dispose(); $arcPen.Dispose(); $path.Dispose(); $cream.Dispose()
  return $bmp
}

function Save-Png([int]$size, [string]$path) {
  $b = New-NearHerBitmap $size
  $b.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $b.Dispose()
}

Save-Png 192 "$root\web\icons\Icon-192.png"
Save-Png 512 "$root\web\icons\Icon-512.png"
Save-Png 192 "$root\web\icons\Icon-maskable-192.png"
Save-Png 512 "$root\web\icons\Icon-maskable-512.png"
Save-Png 48 "$root\web\favicon.png"

# ICO: 32-bit BMP entries for small sizes, PNG entry for 256x256.
$entries = @()
foreach ($sz in @(16, 32, 48, 64, 128, 256)) {
  $bmp = New-NearHerBitmap $sz
  if ($sz -eq 256) {
    $pngStream = New-Object IO.MemoryStream
    $bmp.Save($pngStream, [System.Drawing.Imaging.ImageFormat]::Png)
    $entries += @{ Size = $sz; Data = $pngStream.ToArray() }
    $pngStream.Dispose()
  } else {
    $w = $sz; $h = $sz
    $bd = $bmp.LockBits((New-Object System.Drawing.Rectangle(0, 0, $w, $h)), [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $stride = $bd.Stride
    $buf = New-Object byte[] ($stride * $h)
    [Runtime.InteropServices.Marshal]::Copy($bd.Scan0, $buf, 0, $buf.Length)
    $bmp.UnlockBits($bd)
    $maskStride = [int]([Math]::Ceiling($w / 32.0) * 4)
    $ms = New-Object IO.MemoryStream
    $bw = New-Object IO.BinaryWriter($ms)
    $bw.Write([uint32]40); $bw.Write([int32]$w); $bw.Write([int32]($h * 2)); $bw.Write([uint16]1); $bw.Write([uint16]32)
    $bw.Write([uint32]0); $bw.Write([uint32]($w * $h * 4 + $maskStride * $h)); $bw.Write([int32]0); $bw.Write([int32]0); $bw.Write([uint32]0); $bw.Write([uint32]0)
    for ($y = $h - 1; $y -ge 0; $y--) {
      $row = $y * $stride
      for ($x = 0; $x -lt $w; $x++) {
        $i = $row + $x * 4
        $bw.Write($buf[$i]); $bw.Write($buf[$i + 1]); $bw.Write($buf[$i + 2]); $bw.Write($buf[$i + 3])
      }
    }
    for ($y = $h - 1; $y -ge 0; $y--) {
      $row = $y * $stride
      $m = New-Object byte[] $maskStride
      for ($x = 0; $x -lt $w; $x++) {
        if ($buf[$row + $x * 4 + 3] -lt 8) { $m[[int][Math]::Floor($x / 8)] = $m[[int][Math]::Floor($x / 8)] -bor (0x80 -shr ($x % 8)) }
      }
      $bw.Write($m)
    }
    $bw.Flush()
    $entries += @{ Size = $sz; Data = $ms.ToArray() }
    $bw.Dispose(); $ms.Dispose()
  }
  $bmp.Dispose()
}

$icoStream = New-Object IO.MemoryStream
$iw = New-Object IO.BinaryWriter($icoStream)
$iw.Write([uint16]0); $iw.Write([uint16]1); $iw.Write([uint16]$entries.Count)
$offset = 6 + 16 * $entries.Count
foreach ($e in $entries) {
  $s = $e.Size
  $dim = 0
  if ($s -lt 256) { $dim = $s }
  $iw.Write([byte]$dim); $iw.Write([byte]$dim); $iw.Write([byte]0); $iw.Write([byte]0)
  $iw.Write([uint16]1); $iw.Write([uint16]32); $iw.Write([uint32]$e.Data.Length); $iw.Write([uint32]$offset)
  $offset += $e.Data.Length
}
foreach ($e in $entries) { $iw.Write([byte[]]$e.Data) }
$iw.Flush()
[IO.File]::WriteAllBytes("$root\windows\runner\resources\app_icon.ico", $icoStream.ToArray())
$iw.Dispose(); $icoStream.Dispose()
Write-Output 'NearHer icons generated'
