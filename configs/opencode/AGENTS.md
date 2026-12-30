# Правила

- Для открытия сайтов, проверки верстки и кликов используй встроенный браузер Orca через CLI-команды `orca` (`orca goto`, `orca snapshot`, `orca click`, `orca screenshot`). Не запускай Playwright или обычный Chrome.
- Если пользователь выбрал DeepSeek (модель или агента DeepSeek Harness), субагентов запускай через DeepSeek Harness: в Orca — воркеры с `--agent dsh` (`orca orchestration worker-start --agent dsh ...`), вне Orca — `dsh --profile headless "<задача>"`; не используй встроенных субагентов других агентов.
- Для выполнения команд на удалённой машине `remote-linux` используй локальный helper `orca-remote-exec '<команда>'` (работает через Orca terminal). Обычный Bash-tool выполняет команды только на Mac.
