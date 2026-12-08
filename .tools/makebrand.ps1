$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\logotool.ps1"
$proj = Split-Path $PSScriptRoot -Parent
$br = "$proj\branding"
$media = "$proj\OpenAchievement\Media"
foreach ($d in "$br\logo", "$br\icon", "$br\banner", "$br\social", "$br\source", $media) { New-Item -ItemType Directory -Force $d | Out-Null }
# Source image: branding\source\OA-original.png (replace it to rebuild everything)

$src = [Drawing.Bitmap]::FromFile("$br\source\OA-original.png")
$k = [LogoTool]::Key($src, 6)
$clear = [Drawing.Color]::Transparent
$full = [LogoTool]::Bounds($k)                                   # whole logo, trimmed
# "OpenAchievement" nameplate: cut from the logo, then everything outside its own outline
# (emblem, trophy stem, side diamonds) cleared. Outline points are in source-image pixels.
$px0 = 20; $py0 = 398
$plateSrc = New-Object Drawing.Rectangle $px0, $py0, 1496, 342
function Shift([int[]]$v, [int]$by) { [int[]]($v | ForEach-Object { $_ - $by }) }
$topX = Shift @(20, 120, 452, 502, 1040, 1090, 1415, 1516) $px0; $topY = Shift @(500, 401, 401, 452, 452, 401, 401, 500) $py0
$botX = Shift @(20, 130, 1406, 1516) $px0;                         $botY = Shift @(650, 740, 740, 650) $py0
$plateCrop = $k.Clone($plateSrc, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
$plateImg = [LogoTool]::ClearOutside($plateCrop, $topX, $topY, $botX, $botY)
$plate = New-Object Drawing.Rectangle 0, 0, $plateImg.Width, $plateImg.Height
$cx = 765; $cy = 810; $r = 103                                    # checkmark badge circle
$badge = New-Object Drawing.Rectangle ($cx - $r), ($cy - $r), (2 * $r), (2 * $r)

function Save-Png($bmp, $path) { $bmp.Save($path, [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose(); Split-Path $path -Leaf }

# Round badge icon: draw the square crop through an anti-aliased circle.
function New-Badge([int]$size) {
    $sq = [LogoTool]::Fit($k, $badge, $size, $size, 0, $clear)
    $out = New-Object Drawing.Bitmap $size, $size, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($out)
    $g.SmoothingMode = 'AntiAlias'
    $brush = New-Object Drawing.TextureBrush $sq
    $g.FillEllipse($brush, 0, 0, $size, $size)
    $g.Dispose(); $brush.Dispose(); $sq.Dispose()
    $out
}

# Full logo, transparent, by width
Save-Png ([LogoTool]::Fit($k, $full, $full.Width, $full.Height, 0, $clear)) "$br\logo\OpenAchievement-logo-full.png"
foreach ($w in 1024, 512, 256) {
    $h = [int][Math]::Round($w * $full.Height / $full.Width)
    Save-Png ([LogoTool]::Fit($k, $full, $w, $h, 0, $clear)) "$br\logo\OpenAchievement-logo-$w.png"
}
# Square logo (avatars, CurseForge/Wago project icons)
foreach ($w in 1024, 512, 400) {
    Save-Png ([LogoTool]::Fit($k, $full, $w, $w, [int]($w * 0.04), $clear)) "$br\logo\OpenAchievement-logo-square-$w.png"
}
# Nameplate banner
foreach ($w in 1024, 512) {
    $h = [int][Math]::Round($w * $plate.Height / $plate.Width)
    Save-Png ([LogoTool]::Fit($plateImg, $plate, $w, $h, 0, $clear)) "$br\banner\OpenAchievement-banner-$w.png"
}
# Badge icons (source circle is ~206 px, so 256 is the largest that stays sharp)
foreach ($w in 256, 128, 64, 32, 16) { Save-Png (New-Badge $w) "$br\icon\OpenAchievement-icon-$w.png" }

# GitHub social preview 1280x640: logo on the addon's dark background
$soc = New-Object Drawing.Bitmap 1280, 640
$g = [Drawing.Graphics]::FromImage($soc)
$rect = New-Object Drawing.Rectangle 0, 0, 1280, 640
$grad = New-Object Drawing.Drawing2D.LinearGradientBrush $rect, ([Drawing.Color]::FromArgb(255, 14, 18, 32)), ([Drawing.Color]::FromArgb(255, 23, 23, 30)), 90.0
$g.FillRectangle($grad, $rect)
$logo = [LogoTool]::Fit($k, $full, 1280, 640, 40, $clear)
$g.DrawImage($logo, 0, 0)
$g.Dispose(); $logo.Dispose()
Save-Png $soc "$br\social\OpenAchievement-social-1280x640.png"

# In-game textures (TGA, power-of-two sizes)
$icon = New-Badge 128; [LogoTool]::SaveTga($icon, "$media\Icon.tga"); $icon.Dispose(); "Media\Icon.tga"
$ban = [LogoTool]::Fit($plateImg, $plate, 512, 128, 0, $clear); [LogoTool]::SaveTga($ban, "$media\Banner.tga"); $ban.Dispose(); "Media\Banner.tga"
