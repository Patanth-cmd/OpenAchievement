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
$plate = New-Object Drawing.Rectangle 20, 400, 1496, 335          # "OpenAchievement" nameplate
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
    Save-Png ([LogoTool]::Fit($k, $plate, $w, $h, 0, $clear)) "$br\banner\OpenAchievement-banner-$w.png"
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
$ban = [LogoTool]::Fit($k, $plate, 512, 128, 0, $clear); [LogoTool]::SaveTga($ban, "$media\Banner.tga"); $ban.Dispose(); "Media\Banner.tga"
