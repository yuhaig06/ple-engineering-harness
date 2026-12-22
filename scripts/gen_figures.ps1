# Generates the 3 required Kaggle writeup figures using System.Drawing (Windows PowerShell 5.1+)
param([string]$Repo = "C:\Users\toibi\ple-work\harness")
Add-Type -AssemblyName System.Drawing
$stats = Get-Content "$Repo\devstats.json" -Raw | ConvertFrom-Json
$out = "$Repo\writeup\figures"
New-Item -ItemType Directory -Force -Path $out | Out-Null

$fontTitle = New-Object System.Drawing.Font("Segoe UI", 16, [System.Drawing.FontStyle]::Bold)
$fontHead  = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
$fontBody  = New-Object System.Drawing.Font("Segoe UI", 9)
$fontSmall = New-Object System.Drawing.Font("Segoe UI", 8)
$black  = [System.Drawing.Color]::FromArgb(30,41,59)
$blue   = [System.Drawing.Color]::FromArgb(2,132,199)
$navy   = [System.Drawing.Color]::FromArgb(6,40,61)
$grid   = [System.Drawing.Color]::FromArgb(226,232,240)
$discColors = @{
  structural = [System.Drawing.Color]::FromArgb(192,38,211)
  civil      = [System.Drawing.Color]::FromArgb(22,163,74)
  electrical = [System.Drawing.Color]::FromArgb(234,88,12)
  mechanical = [System.Drawing.Color]::FromArgb(79,70,229)
}
function New-Canvas($w,$h,$bg){ $b=New-Object System.Drawing.Bitmap($w,$h); $g=[System.Drawing.Graphics]::FromImage($b); $g.SmoothingMode='AntiAlias'; $g.Clear($bg); return @($b,$g) }
function Save-Png($bmp,$path){ $bmp.Save($path,[System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose() }

# ---------- FIG 1: Architecture diagram ----------
$W=1600;$H=620; $c=New-Canvas $W $H ([System.Drawing.Color]::White); $b=$c[0];$g=$c[1]
$g.DrawString("PLE Agent Harness - Architecture (Pi coding agent on google-cloud/claude-opus-5-5)",$fontTitle,(New-Object System.Drawing.SolidBrush $navy),30,24)
$boxes = @(
  @{t="Task Prompt + Files"; s="85 expert-reviewed long-horizon eng. tasks`n(structural / civil / electrical / mechanical)"; x=30;  w=250; h=120},
  @{t="Workspace Discovery"; s="Reconn: index .ifc/.dxf/.pdf/.xlsx/.csv`nRead instruction -> targeted reads,`nnever dump raw specs"; x=330; w=250; h=120},
  @{t="Pi Agent Loop"; s="Planner/Solver: model calls,`ntool calls, retries,`nconversation compaction`n(thinking=max, STOP_BEFORE=90s)"; x=630; w=250; h=120},
  @{t="Task Toolbelt"; s="task-tools.ts -> taskbridge.Relay`nread/write/edit/bash on task container`n+ proxied MCP servers"; x=930; w=250; h=120},
  @{t="Pre-Submit Gate"; s="Deliverables written to exact paths;`nfinal_message.md summary;`nartifacts/ -> dev graders"; x=1230; w=250; h=120}
)
$pen = New-Object System.Drawing.Pen($blue,3)
$prevRight = 0
foreach($bx in $boxes){
  $r = New-Object System.Drawing.Rectangle($bx.x, 210, $bx.w, $bx.h)
  $g.FillRectangle((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(240,249,255))),$r)
  $g.DrawRectangle($pen,$r)
  $g.DrawString($bx.t,$fontHead,(New-Object System.Drawing.SolidBrush $navy),($bx.x+14),240)
  $g.DrawString($bx.s,$fontBody,(New-Object System.Drawing.SolidBrush $black),($bx.x+14),285)
  if($prevRight -gt 0){ $g.DrawLine($pen,$prevRight+6,270,($bx.x-6),270); $g.DrawString("->",$fontHead,(New-Object System.Drawing.SolidBrush $blue),($bx.x-24),258) }
  $prevRight = $bx.x + $bx.w
}
# bottom notes
$notes = @(
  "Model route: evaluator-injected google-cloud endpoint (MODEL_BASE_URL/MODEL_API_KEY) - zero local keys,",
  "runtime egress-restricted, 2 CPU / 4 GB per task container. Dev artifacts: 29 tasks graded, mean reward 0.4912.",
  "Token efficiency: Pi compacts conversation automatically; STOP_BEFORE_SEC guards deadline; UNKNOWN_MODEL caps limits."
)
$y=430
foreach($n in $notes){ $g.DrawString($n,$fontBody,(New-Object System.Drawing.SolidBrush $black),40,$y); $y+=24 }
Save-Png $b "$out\fig1_architecture.png"; $g.Dispose()

# ---------- FIG 2: Score vs cost (steps proxy) ----------
$W=1400;$H=760; $c=New-Canvas $W $H ([System.Drawing.Color]::White); $b=$c[0];$g=$c[1]
$g.DrawString("Dev-set score vs agent steps (cost proxy) - 29 public dev tasks, claude-opus-5-5",$fontTitle,(New-Object System.Drawing.SolidBrush $navy),30,20)
$ml=90;$mr=40;$mt=60;$mb=80
$pw=$W-$ml-$mr;$ph=$H-$mt-$mb
$maxSteps=170;$maxR=1.05
# grid + axes
$penGrid=New-Object System.Drawing.Pen $grid,1
for($i=0;$i -le 5;$i++){ $y=$mt+$ph-($i/5)*$ph; $g.DrawLine($penGrid,$ml,$y,($ml+$pw),$y)
  $steps=[math]::Round($i/5*$maxSteps); $g.DrawString("$steps",$fontSmall,(New-Object System.Drawing.SolidBrush $black),($ml-34),($y-8)) }
for($i=0;$i -le 5;$i++){ $x=$ml+($i/5)*$pw; $g.DrawString("$([math]::Round($i/5*1.0,1))",$fontSmall,(New-Object System.Drawing.SolidBrush $black),($x-10),($mt+$ph+8)) }
$g.DrawString("reward",$fontHead,(New-Object System.Drawing.SolidBrush $navy),20,($mt+$ph/2))
$g.DrawString("agent steps ->",$fontHead,(New-Object System.Drawing.SolidBrush $navy),($ml+$pw/2-50),($H-30))
# mean lines
$meanX=[math]::Round(($stats.rows | Measure-Object steps -Average).Average)
$g.DrawLine((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(220,38,38)),2),(($ml+($meanX/$maxSteps)*$pw)),$mt,(($ml+($meanX/$maxSteps)*$pw)),($mt+$ph))
$g.DrawString("mean steps=$meanX",$fontSmall,(New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(220,38,38))),($ml+($meanX/$maxSteps)*$pw+6),($mt+10))
$meanR=$stats.mean
$yMean=$mt+$ph-($meanR/$maxR)*$ph
$g.DrawLine((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(5,150,105)),2),$ml,$yMean,($ml+$pw),$yMean)
$g.DrawString("mean reward=$meanR",$fontSmall,(New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(5,150,105))),($ml+$pw-160),($yMean-18))
# points
foreach($r in $stats.rows){
  $x=$ml+($r.steps/$maxSteps)*$pw; $y=$mt+$ph-($r.reward/$maxR)*$ph
  $col=$discColors[$r.discipline]
  $g.FillEllipse((New-Object System.Drawing.SolidBrush $col),($x-6),($y-6),12,12)
  $g.DrawEllipse((New-Object System.Drawing.Pen $black,1),($x-6),($y-6),12,12)
}
# legend
$lx=$ml+10;$ly=$H-52
foreach($d in @('structural','civil','electrical','mechanical')){
  $g.FillRectangle((New-Object System.Drawing.SolidBrush $discColors[$d]),$lx,$ly,12,12)
  $g.DrawString($d,$fontSmall,(New-Object System.Drawing.SolidBrush $black),($lx+16),$ly)
  $lx+=110
}
Save-Png $b "$out\fig2_score_vs_cost.png"; $g.Dispose()

# ---------- FIG 3: Failure breakdown by discipline ----------
$W=1200;$H=700; $c=New-Canvas $W $H ([System.Drawing.Color]::White); $b=$c[0];$g=$c[1]
$g.DrawString("Dev-set outcome by engineering discipline - reward distribution & failures (reward < 0.5)",$fontTitle,(New-Object System.Drawing.SolidBrush $navy),30,20)
$ml=90;$mr=40;$mt=70;$mb=90
$pw=$W-$ml-$mr;$ph=$H-$mt-$mb
$maxV=1.0
$penAxis=New-Object System.Drawing.Pen $black,2
$g.DrawLine($penAxis,$ml,$mt,$ml,($mt+$ph)); $g.DrawLine($penAxis,$ml,($mt+$ph),($ml+$pw),($mt+$ph))
$penGrid=New-Object System.Drawing.Pen $grid,1
for($i=0;$i -le 4;$i++){ $y=$mt+$ph-($i/4)*$ph; $g.DrawLine($penGrid,$ml,$y,($ml+$pw),$y); $g.DrawString("$([math]::Round($i/4,2))",$fontSmall,(New-Object System.Drawing.SolidBrush $black),($ml-38),($y-8)) }
$n=$stats.byDisc.Count; $slot=$pw/$n; $barW=110
$idx=0
foreach($d in $stats.byDisc){
  $cx=$ml+$slot*$idx+($slot-$barW)/2
  $h1=$ph*$d.mean; $y1=$mt+$ph-$h1
  $g.FillRectangle((New-Object System.Drawing.SolidBrush $discColors[$d.name]),([int]$cx),([int]$y1),$barW,[int]$h1)
  $g.DrawRectangle((New-Object System.Drawing.Pen $black,1),([int]$cx),([int]$y1),$barW,[int]$h1)
  $g.DrawString("mean $($d.mean)",$fontHead,(New-Object System.Drawing.SolidBrush $navy),([int]$cx-20),([int]$y1-26))
  $g.DrawString("$($d.name) (n=$($d.n))",$fontBody,(New-Object System.Drawing.SolidBrush $black),([int]$cx-10),($mt+$ph+12))
  $g.DrawString("fails: $($d.fails)/$($d.n)",$fontSmall,(New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(220,38,38))),([int]$cx-5),($mt+$ph+32))
  $idx++
}
$g.DrawString("mean task reward",$fontHead,(New-Object System.Drawing.SolidBrush $navy),20,($mt+$ph/2))
Save-Png $b "$out\fig3_failure_breakdown.png"; $g.Dispose()
Write-Host "Figures written to $out"
