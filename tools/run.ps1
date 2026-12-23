param([switch]$Editor, [switch]$Tests)
$ErrorActionPreference = 'Stop'
$taskRoot = Split-Path -Parent $PSScriptRoot
$taskGodot = Join-Path $taskRoot '.local\godot\Godot_v4.7.2-stable_win64_console.exe'
if (-not (Test-Path -LiteralPath $taskGodot)) {
    throw 'Godot 4.7.2 not found. Run tools/setup.ps1 once, or open project.godot in Godot 4.7.2.'
}
if ($Tests) {
    $testLog = Join-Path $taskRoot '.local/test-engine.log'
    & $taskGodot --headless --path $taskRoot --log-file $testLog --editor --import
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_simulation.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_security.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_title.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_regions.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_island_setup.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_fair_routes.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_fair.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_community.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_new_chapter.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_island_life.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_turn_presentation.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_learning_path.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_causal_logic.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_economy_integrity.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --fixed-fps 120 --path $taskRoot --log-file $testLog --script res://tests/test_map_changes.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_event_signs.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_sign_map.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --fixed-fps 120 --path $taskRoot --log-file $testLog --script res://tests/test_mobile_layout.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --fixed-fps 120 --path $taskRoot --log-file $testLog --script res://tests/test_chapter_ui.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --fixed-fps 120 --path $taskRoot --log-file $testLog --script res://tests/test_island_life_ui.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --fixed-fps 120 --path $taskRoot --log-file $testLog --script res://tests/test_touch_course_ui.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_transfer.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --fixed-fps 120 --path $taskRoot --log-file $testLog --script res://tests/test_navigation_ui.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --fixed-fps 120 --path $taskRoot --log-file $testLog --script res://tests/test_navigation_edges.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $taskGodot --headless --fixed-fps 120 --path $taskRoot --log-file $testLog --script res://tests/test_first_fair.gd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    # Godot may exit successfully after an assertion in a coroutine.
    $smokeLog = Join-Path $taskRoot '.local/ui-smoke.log'
    & $taskGodot --headless --path $taskRoot --fixed-fps 120 --quit-after 2000 --log-file $smokeLog -- --ui-test --save-path=res://.local/45smoke.json
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    $smoke = Get-Content -LiteralPath $smokeLog -Raw
    foreach ($marker in @('FIRST_MOVES_OK', 'MARKET_DECISIONS_OK', 'UI_TEST_OK')) {
        if (!$smoke.Contains($marker)) { throw "UI smoke test missing $marker" }
    }
    if ($smoke.Contains('SCRIPT ERROR:')) { throw 'UI smoke test script error' }
    & $taskGodot --headless --path $taskRoot --log-file $testLog --script res://tests/test_localization.gd
} elseif ($Editor) {
    & $taskGodot --path $taskRoot --editor
} else {
    & $taskGodot --path $taskRoot
}
exit $LASTEXITCODE
