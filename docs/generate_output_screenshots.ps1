Add-Type -AssemblyName System.Drawing

$rootDir = Split-Path $PSScriptRoot -Parent
$outputDir = $PSScriptRoot

$canvasWidth = 1400
$canvasHeight = 900

$titleFont = New-Object System.Drawing.Font("Arial", 26, [System.Drawing.FontStyle]::Bold)
$subtitleFont = New-Object System.Drawing.Font("Arial", 16, [System.Drawing.FontStyle]::Bold)
$textFont = New-Object System.Drawing.Font("Arial", 13, [System.Drawing.FontStyle]::Regular)
$smallFont = New-Object System.Drawing.Font("Arial", 11, [System.Drawing.FontStyle]::Regular)
$monoFont = New-Object System.Drawing.Font("Consolas", 12, [System.Drawing.FontStyle]::Regular)

$blackBrush = [System.Drawing.Brushes]::Black
$whiteBrush = [System.Drawing.Brushes]::White
$lightGrayBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(245, 245, 245))
$cardBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(250, 250, 250))
$borderPen = New-Object System.Drawing.Pen([System.Drawing.Color]::Black, 2)
$softBorderPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(180, 180, 180), 2)
$darkPanelBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(36, 36, 36))
$greenBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(232, 247, 237))
$blueBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(235, 244, 255))

function New-Canvas {
    $bitmap = New-Object System.Drawing.Bitmap $canvasWidth, $canvasHeight
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.Clear([System.Drawing.Color]::White)
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $graphics.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
    return @{ Bitmap = $bitmap; Graphics = $graphics }
}

function Draw-Card {
    param (
        [System.Drawing.Graphics]$Graphics,
        [float]$X,
        [float]$Y,
        [float]$Width,
        [float]$Height,
        [System.Drawing.Brush]$FillBrush = $cardBrush,
        [System.Drawing.Pen]$Pen = $softBorderPen
    )

    $Graphics.FillRectangle($FillBrush, $X, $Y, $Width, $Height)
    $Graphics.DrawRectangle($Pen, $X, $Y, $Width, $Height)
}

function Draw-WrappedText {
    param (
        [System.Drawing.Graphics]$Graphics,
        [string]$Text,
        [System.Drawing.Font]$Font,
        [System.Drawing.Brush]$Brush,
        [float]$X,
        [float]$Y,
        [float]$Width,
        [float]$Height
    )

    $format = New-Object System.Drawing.StringFormat
    $format.Alignment = [System.Drawing.StringAlignment]::Near
    $format.LineAlignment = [System.Drawing.StringAlignment]::Near
    $rect = [System.Drawing.RectangleF]::new($X, $Y, $Width, $Height)
    $Graphics.DrawString($Text, $Font, $Brush, $rect, $format)
    $format.Dispose()
}

function Draw-BulletList {
    param (
        [System.Drawing.Graphics]$Graphics,
        [string[]]$Items,
        [float]$X,
        [float]$Y,
        [float]$Width,
        [System.Drawing.Font]$Font
    )

    [float]$lineY = $Y
    foreach ($item in $Items) {
        $Graphics.DrawString("- " + $item, $Font, $blackBrush, $X, $lineY)
        $lineY += 32
    }
}

function Draw-ImageFit {
    param (
        [System.Drawing.Graphics]$Graphics,
        [System.Drawing.Image]$Image,
        [float]$X,
        [float]$Y,
        [float]$Width,
        [float]$Height
    )

    $ratioX = $Width / $Image.Width
    $ratioY = $Height / $Image.Height
    $ratio = [Math]::Min($ratioX, $ratioY)
    $drawWidth = [float]($Image.Width * $ratio)
    $drawHeight = [float]($Image.Height * $ratio)
    $drawX = [float]($X + (($Width - $drawWidth) / 2))
    $drawY = [float]($Y + (($Height - $drawHeight) / 2))
    $Graphics.DrawImage($Image, $drawX, $drawY, $drawWidth, $drawHeight)
}

function Save-Canvas {
    param (
        [hashtable]$Canvas,
        [string]$Path
    )

    $Canvas.Bitmap.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
    $Canvas.Graphics.Dispose()
    $Canvas.Bitmap.Dispose()
}

function Get-SampleImagePath {
    param (
        [string]$Letter
    )

    $folder = Join-Path $rootDir ("data\" + $Letter)
    $file = Get-ChildItem $folder -File | Sort-Object Name | Select-Object -First 1
    return $file.FullName
}

function Create-WelcomeScreen {
    $canvas = New-Canvas
    $g = $canvas.Graphics

    Draw-Card -Graphics $g -X 30 -Y 30 -Width 240 -Height 840 -FillBrush $lightGrayBrush
    $g.DrawString("Navigation", $subtitleFont, $blackBrush, 55, 60)
    Draw-Card -Graphics $g -X 50 -Y 115 -Width 200 -Height 55 -FillBrush $greenBrush
    $g.DrawString("Welcome", $textFont, $blackBrush, 115, 132)
    Draw-Card -Graphics $g -X 50 -Y 185 -Width 200 -Height 55
    $g.DrawString("Sign -> Voice", $textFont, $blackBrush, 92, 202)
    Draw-Card -Graphics $g -X 50 -Y 255 -Width 200 -Height 55
    $g.DrawString("Voice -> Sign", $textFont, $blackBrush, 92, 272)

    $g.DrawString("Bidirectional Sign Language System", $titleFont, $blackBrush, 320, 55)
    $g.DrawString("Welcome Screen", $subtitleFont, $blackBrush, 323, 100)

    $logoPath = Join-Path $outputDir "output_screenshots\image1.png"
    if (Test-Path $logoPath) {
        $logo = [System.Drawing.Image]::FromFile($logoPath)
        Draw-Card -Graphics $g -X 940 -Y 55 -Width 360 -Height 220
        Draw-ImageFit -Graphics $g -Image $logo -X 960 -Y 75 -Width 320 -Height 180
        $logo.Dispose()
    }

    Draw-Card -Graphics $g -X 320 -Y 150 -Width 580 -Height 300
    $g.DrawString("Project Overview", $subtitleFont, $blackBrush, 345, 175)
    Draw-WrappedText -Graphics $g -Text "This interface converts hand gestures into text and voice in real time using a webcam, machine learning, and speech synthesis. It also supports reverse communication by converting spoken input into sign output." -Font $textFont -Brush $blackBrush -X 345 -Y 220 -Width 530 -Height 110
    Draw-BulletList -Graphics $g -Items @(
        "Real-time hand gesture recognition",
        "Text and speech output",
        "Voice-to-sign visual response",
        "Simple Streamlit-based user interface"
    ) -X 350 -Y 315 -Width 520 -Font $textFont

    Draw-Card -Graphics $g -X 320 -Y 490 -Width 980 -Height 305 -FillBrush $blueBrush
    $g.DrawString("How It Works", $subtitleFont, $blackBrush, 345, 515)
    Draw-BulletList -Graphics $g -Items @(
        "Step 1: User shows a sign to the webcam.",
        "Step 2: MediaPipe extracts hand landmarks.",
        "Step 3: Random Forest predicts the gesture label.",
        "Step 4: Recognized text is spoken using text-to-speech.",
        "Step 5: Spoken words can be converted back into sign images."
    ) -X 350 -Y 560 -Width 900 -Font $textFont

    $outPath = Join-Path $outputDir "output_screen_1_welcome.png"
    Save-Canvas -Canvas $canvas -Path $outPath
}

function Create-SignToVoiceScreen {
    $canvas = New-Canvas
    $g = $canvas.Graphics

    $g.DrawString("Sign Language -> Voice Converter", $titleFont, $blackBrush, 40, 35)
    $g.DrawString("Output Screen", $subtitleFont, $blackBrush, 44, 78)

    Draw-Card -Graphics $g -X 40 -Y 120 -Width 900 -Height 700
    $g.DrawString("Live Camera Feed", $subtitleFont, $blackBrush, 65, 145)

    $samplePath = Get-SampleImagePath -Letter "A"
    $sample = [System.Drawing.Image]::FromFile($samplePath)
    Draw-Card -Graphics $g -X 70 -Y 190 -Width 840 -Height 470 -FillBrush $lightGrayBrush
    Draw-ImageFit -Graphics $g -Image $sample -X 90 -Y 210 -Width 800 -Height 430
    $sample.Dispose()

    $g.FillRectangle($darkPanelBrush, 70, 190, 840, 52)
    $g.DrawString("Word: A", $subtitleFont, $whiteBrush, 95, 204)
    $g.FillRectangle($darkPanelBrush, 70, 608, 840, 52)
    $g.DrawString("Sentence: A", $subtitleFont, $whiteBrush, 95, 622)

    Draw-Card -Graphics $g -X 980 -Y 120 -Width 380 -Height 700
    $g.DrawString("Controls & Info", $subtitleFont, $blackBrush, 1005, 145)
    Draw-BulletList -Graphics $g -Items @(
        "Selected Model: ASL",
        "Language: en",
        "Current Prediction: A",
        "Voice Output: Enabled",
        "Gesture Stability: 3 frames"
    ) -X 1010 -Y 200 -Width 320 -Font $textFont

    Draw-Card -Graphics $g -X 1005 -Y 390 -Width 330 -Height 90 -FillBrush $greenBrush
    $g.DrawString("Recognized Word", $smallFont, $blackBrush, 1025, 410)
    $g.DrawString("A", $titleFont, $blackBrush, 1160, 425)

    Draw-Card -Graphics $g -X 1005 -Y 505 -Width 330 -Height 120 -FillBrush $blueBrush
    $g.DrawString("Generated Speech", $smallFont, $blackBrush, 1025, 525)
    Draw-WrappedText -Graphics $g -Text "The system converts the recognized gesture into audible speech for the listener." -Font $textFont -Brush $blackBrush -X 1025 -Y 555 -Width 290 -Height 55

    Draw-Card -Graphics $g -X 1005 -Y 650 -Width 330 -Height 120
    $g.DrawString("Status", $smallFont, $blackBrush, 1025, 670)
    $g.DrawString("Camera active", $textFont, $blackBrush, 1025, 705)
    $g.DrawString("Prediction stable", $textFont, $blackBrush, 1025, 735)

    $outPath = Join-Path $outputDir "output_screen_2_sign_to_voice.png"
    Save-Canvas -Canvas $canvas -Path $outPath
}

function Create-VoiceToSignScreen {
    $canvas = New-Canvas
    $g = $canvas.Graphics

    $g.DrawString("Voice -> Sign Language Converter", $titleFont, $blackBrush, 40, 35)
    $g.DrawString("Output Screen", $subtitleFont, $blackBrush, 44, 78)

    Draw-Card -Graphics $g -X 40 -Y 130 -Width 1320 -Height 140 -FillBrush $blueBrush
    $g.DrawString("Recognized Speech", $subtitleFont, $blackBrush, 70, 160)
    $g.DrawString("You said: HELLO", $titleFont, $blackBrush, 70, 200)

    Draw-Card -Graphics $g -X 40 -Y 310 -Width 1320 -Height 520
    $g.DrawString("Sign Language Output", $subtitleFont, $blackBrush, 70, 340)

    $letters = @("H", "E", "L", "L", "O")
    [float]$x = 70
    foreach ($letter in $letters) {
        $imgPath = Get-SampleImagePath -Letter $letter
        $img = [System.Drawing.Image]::FromFile($imgPath)
        Draw-Card -Graphics $g -X $x -Y 390 -Width 220 -Height 360 -FillBrush $lightGrayBrush
        $g.DrawString($letter, $titleFont, $blackBrush, $x + 95, 410)
        Draw-ImageFit -Graphics $g -Image $img -X ($x + 15) -Y 470 -Width 190 -Height 240
        $img.Dispose()
        $x += 250
    }

    $outPath = Join-Path $outputDir "output_screen_3_voice_to_sign.png"
    Save-Canvas -Canvas $canvas -Path $outPath
}

Create-WelcomeScreen
Create-SignToVoiceScreen
Create-VoiceToSignScreen

$titleFont.Dispose()
$subtitleFont.Dispose()
$textFont.Dispose()
$smallFont.Dispose()
$monoFont.Dispose()
$lightGrayBrush.Dispose()
$cardBrush.Dispose()
$borderPen.Dispose()
$softBorderPen.Dispose()
$darkPanelBrush.Dispose()
$greenBrush.Dispose()
$blueBrush.Dispose()
