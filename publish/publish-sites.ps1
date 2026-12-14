<#
  Publish the latest version of each website from its source folder to GitHub.
  Run monthly by the Windows scheduled task "Publish websites to GitHub" (see README.md next to this file).

  Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File publish-sites.ps1 [-Only ii,rur] [-DryRun]

  Modes (sites.json):
    plain - the folder IS the site. Commit everything and push main (GitHub Pages serves main /).
    book  - ii / rur / ist companion sites. The folder holds the SOURCE, which contains private
            consultant-kit files and plaintext access codes. Those are kept out of git (managed block in
            .gitignore). main gets the source; the public site is built with build_book_sites.py
            (kit files AES-encrypted, shared access codes) and pushed to the gh-pages branch,
            which GitHub Pages serves.
#>
param([string[]]$Only, [switch]$DryRun)

$ErrorActionPreference = 'Continue'   # git/robocopy print warnings on stderr; failures are checked via exit codes
if ($Only) { $Only = @($Only | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$cfg  = Get-Content (Join-Path $here 'sites.json') -Raw | ConvertFrom-Json
$log  = Join-Path $here 'publish.log'
$stamp = Get-Date -Format 'yyyy-MM-dd HH:mm'

function Write-Log($msg) {
  $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
  Write-Host $line
  Add-Content -Path $log -Value $line -Encoding UTF8
}

function Invoke-Git {
  param([string]$Dir, [Parameter(ValueFromRemainingArguments = $true)][string[]]$GitArgs)
  $out = & git -C $Dir @GitArgs 2>&1
  if ($LASTEXITCODE -ne 0) { throw "git $($GitArgs -join ' ') failed in ${Dir}: $out" }
  return $out
}

function Publish-Branch($dir, $branch, $message) {
  Invoke-Git $dir add -A | Out-Null
  $changes = & git -C $dir status --porcelain
  if (-not $changes) { Write-Log "  $branch : no changes"; return }
  if ($DryRun) { Write-Log "  $branch : DRY RUN, would commit $(@($changes).Count) changes"; return }
  Invoke-Git $dir commit -q -m $message | Out-Null
  # GitHub itself commits to the branch when the custom domain is changed in Settings > Pages.
  Invoke-Git $dir pull -q --rebase origin $branch | Out-Null
  Invoke-Git $dir push -q origin $branch | Out-Null
  Write-Log "  $branch : pushed $(@($changes).Count) changes"
}

function Get-KitOnlyFiles($folder) {
  $js = "global.window={};require(process.argv[1]);const B=Object.values(window).find(x=>x&&x.consulting);" +
        "const f=a=>(a||[]).map(x=>x.file).filter(Boolean);" +
        "const teach=new Set([...f(B.teaching&&B.teaching.decks),...f(B.teaching&&B.teaching.workbooks)]);" +
        "console.log(JSON.stringify(f(B.consulting.kit).filter(x=>/^assets\/downloads\//.test(x)&&!teach.has(x))))"
  $json = & node -e $js (Join-Path $folder 'data\book-data.js')
  if ($LASTEXITCODE -ne 0) { throw "could not read kit list from $folder" }
  return @($json | ConvertFrom-Json)
}

function Update-PrivateIgnores($folder) {
  # Files that must never reach the public repo.
  $private = @('access-codes.txt', 'data/access-codes.js', '*.bak', '.~lock.*', 'Thumbs.db', 'Desktop.ini')
  $private += Get-KitOnlyFiles $folder
  $dl = Join-Path $folder 'assets\downloads'
  if (Test-Path $dl) {
    $private += Get-ChildItem $dl -File | Where-Object { $_.Extension -eq '' } | ForEach-Object { "assets/downloads/$($_.Name)" }
  }
  $gi = Join-Path $folder '.gitignore'
  $begin = '# >>> publish-managed: private files, kept out of the public repo'
  $end   = '# <<< publish-managed'
  $existing = if (Test-Path $gi) { Get-Content $gi -Raw } else { '' }
  $existing = [regex]::Replace($existing, "(?s)\r?\n?" + [regex]::Escape($begin) + ".*?" + [regex]::Escape($end) + "\r?\n?", "`n")
  $lines = @($begin) + @($private | ForEach-Object { "/$_" -replace '^/\*', '*' -replace '^/\.~', '.~' }) + @($end)
  $block = $lines -join "`n"
  Set-Content -Path $gi -Value ($existing.Trim() + "`n" + $block + "`n").TrimStart() -Encoding ASCII
  foreach ($p in $private) { & git -C $folder rm -r -q --cached --ignore-unmatch -- $p 2>&1 | Out-Null }
}

function Publish-BookSite($site) {
  $folder = $site.folder
  Update-PrivateIgnores $folder
  Publish-Branch $folder 'main' "Source update $stamp"

  # Build the public copy (kit encrypted) into a fresh temp folder.
  $tmp = Join-Path ([IO.Path]::GetTempPath()) ("site-build-" + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory $tmp | Out-Null
  try {
    $out = & py -3 $cfg.bookBuildScript --src $cfg.bookWebsitesRoot --out $tmp --only $site.name 2>&1
    if ($LASTEXITCODE -ne 0) { throw "build failed: $out" }
    Write-Log "  build: $(($out | Select-Object -Last 1))"
    $built = Join-Path $tmp $site.name
    Sync-PagesBranch $site $built
  } finally {
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
  }
}

function Sync-PagesBranch($site, $built) {
    $folder = $site.folder
    # gh-pages worktree outside the source folder.
    $wt = Join-Path $cfg.publishRoot $site.name
    if (-not (Test-Path (Join-Path $wt '.git'))) {
      New-Item -ItemType Directory -Force $cfg.publishRoot | Out-Null
      & git -C $folder fetch -q origin gh-pages 2>&1 | Out-Null
      $remoteHas = (& git -C $folder ls-remote --heads origin gh-pages)
      if ($remoteHas) {
        Invoke-Git $folder worktree add -B gh-pages $wt origin/gh-pages | Out-Null
      } else {
        Invoke-Git $folder worktree add --orphan -b gh-pages $wt | Out-Null
      }
    }
    & robocopy $built $wt /MIR /XD .git /XF .git /NJH /NJS /NDL /NFL /NC /NS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE)" }
    Set-Content -Path (Join-Path $wt 'CNAME') -Value $site.domain -Encoding ASCII
    Set-Content -Path (Join-Path $wt '.nojekyll') -Value '' -Encoding ASCII
    Publish-Branch $wt 'gh-pages' "Publish $stamp"
}

function Publish-DistSite($site) {
  # Source on main (private notes kept out by the folder's .gitignore); the ready-built
  # output folder (e.g. dist) is published as-is to gh-pages. No rebuild: the owner runs the build.
  Publish-Branch $site.folder 'main' "Source update $stamp"
  Sync-PagesBranch $site (Join-Path $site.folder $site.distDir)
}

Write-Log "=== publish run (DryRun=$DryRun) ==="
$failed = @()
foreach ($site in $cfg.sites) {
  if ($Only -and ($Only -notcontains $site.name)) { continue }
  if (-not $site.enabled) { Write-Log "$($site.name): skipped ($($site.note))"; continue }
  Write-Log "$($site.name): $($site.folder)"
  try {
    if (-not (Test-Path (Join-Path $site.folder '.git'))) { throw "not a git repository" }
    if ($site.mode -eq 'book') { Publish-BookSite $site }
    elseif ($site.mode -eq 'dist') { Publish-DistSite $site }
    else { Publish-Branch $site.folder 'main' "Monthly publish $stamp" }
  } catch {
    $failed += $site.name
    Write-Log "  ERROR: $($_.Exception.Message)"
  }
}
# Move the umbrella repo's submodule pointers to the latest commits.
if (-not $Only) {
  try {
    $umbrella = Split-Path -Parent $here
    Write-Log "umbrella: $umbrella"
    & git -C $umbrella submodule update -q --init --remote --depth 1 2>&1 | Out-Null
    Publish-Branch $umbrella 'main' "Update site submodules $stamp"
  } catch { $failed += 'umbrella'; Write-Log "  ERROR: $($_.Exception.Message)" }
}

Write-Log ("=== done; failed: " + ($(if ($failed) { $failed -join ', ' } else { 'none' })))
if ($failed) { exit 1 }
