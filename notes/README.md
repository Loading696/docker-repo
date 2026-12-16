# Мои заметки · Flask и Redis

Основа — [открытый учебный проект Docker Compose Quickstart](https://docs.docker.com/compose/gettingstarted/). Из исходного примера сохранены счётчик просмотров и связка Flask + Redis. Добавлены форма, API заметок, обработка недоступности БД, двухстадийная сборка, проверки готовности, постоянное хранение и опыты. Это учебный сервер для локальной демонстрации.

## Запуск из корня

Нужны Git, Docker с Linux-контейнерами и Compose с поддержкой --wait. Для первой сборки нужен интернет. Python и Redis на компьютере не нужны.

~~~powershell
docker compose up -d --build --wait
docker compose ps
~~~

Откройте http://localhost:8000, добавьте заметку и нажмите «Открыть JSON». Альтернатива в PowerShell

~~~powershell
Invoke-RestMethod http://localhost:8000/notes -Method Post -ContentType application/json -Body '{"text":"Demo"}'
Invoke-RestMethod http://localhost:8000/notes
~~~

POST /notes возвращает 201 и идентификатор. GET /notes выдаёт список. GET /health проверяет связь с Redis. Копировать .env.example не требуется. Чтобы сменить внешний порт, выполните Copy-Item .env.example .env, измените APP_PORT, затем повторите запуск. Внутренние REDIS_HOST=db и REDIS_PORT=6379 оставьте без изменений.

Redis — СУБД типа ключ-значение. Таблиц нет. INCR создаёт счётчик hits при первом просмотре, HSET создаёт хеш notes при первой записи. Поле хеша — UUID, значение — текст. Файл журнала AOF хранится в /data. Том redis_data переживает удаление контейнера. В режиме always Redis синхронизирует журнал при каждой записи.

## Проверка на Windows

Из корня **закоммиченного** проекта выполните в PowerShell

~~~powershell
powershell.exe -NoProfile -File .\experiment.ps1
~~~

Сценарий клонирует локальный Git-репозиторий в соседнюю папку, использует уникальное имя проекта и порт 18080. Изменяет app.py только в копии. При успехе заменяет раздел результатов в этом README. Сверьте строки CACHED и DONE по номеру шага, сохраните README в Git. Копия и её том остаются для проверки. При ошибке перейдите в выведенный каталог копии, установите APP_PORT=18080 и COMPOSE_PROJECT_NAME по имени каталога в окружении PowerShell и проверьте docker compose ps -a и docker compose logs. Если запуск скриптов запрещён, выполните опыты вручную ниже и впишите вывод в конец файла.

### 1. Чистая копия

Из корня исходного репозитория в отдельном окне PowerShell

~~~powershell
$name = 'lab' + (Get-Date -Format yyyyMMddHHmmss)
git clone . "../$name"
Set-Location "../$name"
$env:COMPOSE_PROJECT_NAME = $name
$env:APP_PORT = '18080'
docker compose up -d --build --wait
docker compose ps
$url = 'http://127.0.0.1:18080/notes'
curl.exe -sS $url
Invoke-RestMethod $url -Method Post -ContentType application/json -Body '{"text":"Demo"}'
curl.exe -sS $url
~~~

Новое имя изолирует том. Сравните пустой список и результат чтения с ID из POST. Продолжайте в этом же окне и каталоге.

### 2. Кэш

~~~powershell
docker compose build app
Add-Content app.py '# cache experiment' -Encoding ascii
docker compose --progress=plain build app
~~~

При неизменном requirements.txt слой RUN с pip можно взять из кэша. Изменение содержимого app.py должно вызвать повторный COPY app.py. Сопоставьте идентификаторы шагов с CACHED и DONE.

### 3. Сохранность

~~~powershell
docker compose down
docker volume ls --filter "name=$name"
docker compose up -d --build --wait
curl.exe -sS $url
~~~

Ищите том с именем проекта и суффиксом _redis_data. Сопоставьте ID с первым опытом. Не добавляйте -v к down, иначе потеряете данные этого тома.

### 4. Отказ и восстановление

~~~powershell
docker compose stop db
curl.exe -i $url
docker compose logs --tail 8 app
docker compose start db
docker compose up -d --wait --no-build
curl.exe -i $url
docker compose down
~~~

Приложение обрабатывает исключение Redis и возвращает 503. Лог показывает причину. После готовности БД клиент может открыть соединение заново. Сравните HTTP-статусы и ID. Если понадобился перезапуск, укажите его команду и результат.

<!-- RESULTS -->
## Фактический вывод

Опыты ещё не проведены. Замените этот раздел выводом четырёх опытов вручную или запустите experiment.ps1.

