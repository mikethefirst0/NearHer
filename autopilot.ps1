$ErrorActionPreference = "Continue"
$env:GIT_TERMINAL_PROMPT = "0"
$env:GCM_INTERACTIVE = "never"

$EndTime = (Get-Date).AddHours(8)
$MaxFeatures = 10
$Model = "pplx_asi_deepseek_v4_1_flash_1214"
$Effort = "high"

& perplexity computer status | Out-Null
if ($LASTEXITCODE -ne 0) { Write-Host "Сначала выполните: perplexity login"; exit 1 }

function Invoke-AgentStep {
    param([string]$Timeout, [string]$Prompt)
    if ((Get-Date) -ge $EndTime) { Write-Host "8 часов истекли, остановка."; exit 0 }

    & perplexity computer exec `
        --model $Model `
        --effort $Effort `
        --on-interaction deny `
        --timeout $Timeout `
        --json `
        $Prompt > .autopilot-last.ndjson

    switch ($LASTEXITCODE) {
        0       { return }
        5       { Write-Host "Нужен ввод пользователя, пропуск шага" }
        9       { Write-Host "Закончились кредиты или лимит, остановка"; exit 9 }
        124     { Write-Host "Таймаут шага, идём дальше" }
        default { Write-Host "Ошибка ($LASTEXITCODE), пауза 30с"; Start-Sleep -Seconds 30 }
    }
}

for ($i = 1; $i -le $MaxFeatures; $i++) {
    Write-Host "=== Фича $i / $MaxFeatures ==="
    Invoke-AgentStep "25m" "Прочитай AGENT.md, memory.md, skills/ui-ux-excellence/SKILL.md и git log. Если в очереди есть незавершённая фича — бери её (Фича 1 «Ферритин» обязательна первой), иначе выбери следующую самую ценную фичу ($i/$MaxFeatures), запиши план в memory.md и реализуй её ядро."
    Invoke-AgentStep "35m" "Прочитай AGENT.md, memory.md и skills/ui-ux-excellence/SKILL.md. Заверши внедрение текущей фичи с соблюдением UI/UX стандартов. Собери только android-arm64 и проверь сборку."
    Invoke-AgentStep "25m" "Прочитай AGENT.md и memory.md. Допиши тесты, проверь сборку android-arm64, сделай git commit (Conventional Commits с трейлером) и обнови memory.md. НЕ делай push, PR, релизы и не создавай репозитории — только локальный коммит. Не завершай чужие процессы. Не задавай вопросов: выбирай минимальный вариант и фиксируй решение в memory.md."
}