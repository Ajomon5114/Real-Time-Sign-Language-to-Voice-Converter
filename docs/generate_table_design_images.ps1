Add-Type -AssemblyName System.Drawing

$outputDir = $PSScriptRoot

$titleFont = New-Object System.Drawing.Font("Arial", 16, [System.Drawing.FontStyle]::Bold)
$headerFont = New-Object System.Drawing.Font("Arial", 12, [System.Drawing.FontStyle]::Bold)
$cellFont = New-Object System.Drawing.Font("Arial", 11, [System.Drawing.FontStyle]::Regular)
$titleBrush = [System.Drawing.Brushes]::Black
$textBrush = [System.Drawing.Brushes]::Black
$background = [System.Drawing.Brushes]::White
$borderPen = New-Object System.Drawing.Pen([System.Drawing.Color]::Black, 1)

$tables = @(
    @{
        FileName = "table_1_gesture_dataset.png"
        Title = "Table 1: Gesture Dataset Table"
        Columns = @(
            @{ Header = "Field Name"; Width = 190 },
            @{ Header = "Type"; Width = 120 },
            @{ Header = "Description"; Width = 520 }
        )
        Rows = @(
            @("dataset_id", "Integer", "Unique ID for each record"),
            @("label", "Varchar", "Gesture label such as A, B, space, or del"),
            @("image_path", "Varchar", "Path of the stored gesture image"),
            @("feature_vector", "Text / BLOB", "Extracted hand landmark values"),
            @("dataset_name", "Varchar", "Dataset source such as data or data1")
        )
    },
    @{
        FileName = "table_2_trained_model.png"
        Title = "Table 2: Trained Model Table"
        Columns = @(
            @{ Header = "Field Name"; Width = 190 },
            @{ Header = "Type"; Width = 120 },
            @{ Header = "Description"; Width = 520 }
        )
        Rows = @(
            @("model_id", "Integer", "Unique ID for each model"),
            @("model_name", "Varchar", "Name of the model"),
            @("algorithm", "Varchar", "Classification algorithm used"),
            @("model_file", "Varchar", "Path of saved model file"),
            @("training_dataset", "Varchar", "Dataset used for training"),
            @("accuracy", "Float", "Model accuracy after training")
        )
    },
    @{
        FileName = "table_3_prediction.png"
        Title = "Table 3: Prediction Table"
        Columns = @(
            @{ Header = "Field Name"; Width = 190 },
            @{ Header = "Type"; Width = 120 },
            @{ Header = "Description"; Width = 520 }
        )
        Rows = @(
            @("prediction_id", "Integer", "Unique ID for prediction"),
            @("input_type", "Varchar", "Input mode such as sign or voice"),
            @("detected_value", "Varchar", "Recognized letter, word, or speech text"),
            @("converted_output", "Varchar", "Final output after conversion"),
            @("output_type", "Varchar", "Output format such as text, speech, or sign image"),
            @("time_stamp", "DateTime", "Time of prediction")
        )
    },
    @{
        FileName = "table_4_sign_image_library.png"
        Title = "Table 4: Sign Image Library Table"
        Columns = @(
            @{ Header = "Field Name"; Width = 190 },
            @{ Header = "Type"; Width = 120 },
            @{ Header = "Description"; Width = 520 }
        )
        Rows = @(
            @("image_id", "Integer", "Unique ID for each sign image"),
            @("symbol", "Varchar", "Letter or number represented"),
            @("image_path", "Varchar", "Path of corresponding sign image"),
            @("category", "Varchar", "Alphabet, number, or control sign")
        )
    },
    @{
        FileName = "table_5_text_buffer.png"
        Title = "Table 5: Text Buffer Table"
        Columns = @(
            @{ Header = "Field Name"; Width = 190 },
            @{ Header = "Type"; Width = 120 },
            @{ Header = "Description"; Width = 520 }
        )
        Rows = @(
            @("buffer_id", "Integer", "Unique ID for buffer record"),
            @("current_word", "Varchar", "Current recognized word"),
            @("sentence_text", "Text", "Complete formed sentence"),
            @("status", "Varchar", "Active or cleared")
        )
    }
)

function Get-RowHeight {
    param (
        [System.Drawing.Graphics]$Graphics,
        [object[]]$Row,
        [object[]]$Columns,
        [System.Drawing.Font]$Font
    )

    $padding = 16
    $maxHeight = 34

    for ($i = 0; $i -lt $Columns.Count; $i++) {
        $text = [string]$Row[$i]
        $width = [int]$Columns[$i].Width - $padding
        $size = $Graphics.MeasureString($text, $Font, $width)
        $height = [Math]::Ceiling($size.Height) + $padding
        if ($height -gt $maxHeight) {
            $maxHeight = $height
        }
    }

    return [int]$maxHeight
}

function New-TableImage {
    param (
        [hashtable]$TableSpec
    )

    $margin = 20
    $titleHeight = 46
    $headerHeight = 42

    $measureBitmap = New-Object System.Drawing.Bitmap 1, 1
    $measureGraphics = [System.Drawing.Graphics]::FromImage($measureBitmap)

    $rowHeights = @()
    foreach ($row in $TableSpec.Rows) {
        $rowHeights += Get-RowHeight -Graphics $measureGraphics -Row $row -Columns $TableSpec.Columns -Font $cellFont
    }

    $contentWidth = 0
    foreach ($column in $TableSpec.Columns) {
        $contentWidth += [int]$column.Width
    }

    $totalWidth = $contentWidth + ($margin * 2)
    $totalHeight = ($margin * 2) + $titleHeight + $headerHeight + (($rowHeights | Measure-Object -Sum).Sum)

    $measureGraphics.Dispose()
    $measureBitmap.Dispose()

    $bitmap = New-Object System.Drawing.Bitmap $totalWidth, $totalHeight
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.Clear([System.Drawing.Color]::White)
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $graphics.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit

    $graphics.DrawString($TableSpec.Title, $titleFont, $titleBrush, [float]$margin, [float]$margin)

    [float]$currentY = [float]($margin + $titleHeight)
    [System.Drawing.StringFormat]$stringFormat = New-Object System.Drawing.StringFormat
    $stringFormat.Alignment = [System.Drawing.StringAlignment]::Near
    $stringFormat.LineAlignment = [System.Drawing.StringAlignment]::Near

    foreach ($column in $TableSpec.Columns) {
        [float]$columnWidth = [float][int]$column.Width
        [float]$currentX = if ($null -eq $currentX) { [float]$margin } else { $currentX }
        $rect = [System.Drawing.RectangleF]::new($currentX, $currentY, $columnWidth, [float]$headerHeight)
        $graphics.FillRectangle($background, $rect)
        $graphics.DrawRectangle($borderPen, $currentX, $currentY, $columnWidth, [float]$headerHeight)
        $textRect = [System.Drawing.RectangleF]::new($currentX + 8.0, $currentY + 8.0, $columnWidth - 16.0, [float]$headerHeight - 16.0)
        $graphics.DrawString([string]$column.Header, $headerFont, $textBrush, $textRect, $stringFormat)
        $currentX += $columnWidth
    }

    $currentY += [float]$headerHeight

    for ($rowIndex = 0; $rowIndex -lt $TableSpec.Rows.Count; $rowIndex++) {
        $row = $TableSpec.Rows[$rowIndex]
        [float]$rowHeight = [float][int]$rowHeights[$rowIndex]
        [float]$currentX = [float]$margin

        for ($colIndex = 0; $colIndex -lt $TableSpec.Columns.Count; $colIndex++) {
            [float]$columnWidth = [float][int]$TableSpec.Columns[$colIndex].Width
            $rect = [System.Drawing.RectangleF]::new($currentX, $currentY, $columnWidth, $rowHeight)
            $graphics.FillRectangle($background, $rect)
            $graphics.DrawRectangle($borderPen, $currentX, $currentY, $columnWidth, $rowHeight)
            $textRect = [System.Drawing.RectangleF]::new($currentX + 8.0, $currentY + 8.0, $columnWidth - 16.0, $rowHeight - 16.0)
            $graphics.DrawString([string]$row[$colIndex], $cellFont, $textBrush, $textRect, $stringFormat)
            $currentX += $columnWidth
        }

        $currentY += $rowHeight
    }

    $outPath = Join-Path $outputDir $TableSpec.FileName
    $bitmap.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)

    $stringFormat.Dispose()
    $graphics.Dispose()
    $bitmap.Dispose()
}

foreach ($table in $tables) {
    New-TableImage -TableSpec $table
}

$borderPen.Dispose()
$titleFont.Dispose()
$headerFont.Dispose()
$cellFont.Dispose()
