# Коллекция марок (Django + PostgreSQL + Docker)

Веб-приложение для учёта коллекции марок. Данные можно сохранять в файлы JSON/XML или в базу данных, просматривать из обоих источников, искать по БД через AJAX, редактировать и удалять записи.

Версия без Docker (SQLite), развёрнутая на PythonAnywhere: ССЫЛКА_НА_САЙТ

## Что изменилось в этой версии

- приложение упаковано в Docker-образ (`Dockerfile`);
- `docker-compose.yml` запускает два контейнера: Django (gunicorn) и PostgreSQL;
- вместо SQLite используется PostgreSQL, параметры подключения берутся из переменных окружения;
- база данных, статические файлы и файлы JSON/XML хранятся в томах Docker;
- статика собирается командой `collectstatic` и отдаётся через WhiteNoise;
- секреты хранятся в файле `.env`, который не попадает в репозиторий;
- добавлен скрипт переноса данных из SQLite в PostgreSQL.

## Стек

Python 3.13, Django 6.1, PostgreSQL 17, gunicorn, WhiteNoise, Bootstrap, Docker Compose.

## Структура проекта

```
config/                       настройки Django
stamps/                       приложение «Марки»
data_files/                   файлы JSON/XML
Dockerfile                    сборка образа приложения
docker-compose.yml            запуск Django + PostgreSQL
.dockerignore                 что не попадает в образ
.env.example                  шаблон переменных окружения
migrate_sqlite_to_postgres.sh скрипт переноса данных из SQLite
requirements.txt              зависимости
```

## Переменные окружения

Все настройки передаются через файл `.env` в корне проекта. Шаблон лежит в `.env.example`.

| Переменная | Назначение |
|---|---|
| `DJANGO_SECRET_KEY` | секретный ключ Django |
| `DJANGO_DEBUG` | `1` для разработки, `0` для production |
| `DJANGO_ALLOWED_HOSTS` | разрешённые хосты через запятую |
| `DB_NAME` | имя базы данных |
| `DB_USER` | пользователь PostgreSQL |
| `DB_PASSWORD` | пароль пользователя PostgreSQL |

Адрес БД (`DB_HOST=db`) и тип СУБД (`DB_ENGINE=postgres`) задаются в `docker-compose.yml`.

Файл `.env` добавлен в `.gitignore` и в репозиторий не попадает.

## Запуск для разработки

Нужны Docker Desktop (или Docker Engine) и Docker Compose.

1. Клонировать репозиторий и перейти в папку проекта:

```
git clone https://github.com/MisterMushroom33/Docker.git
cd Docker
```

2. Создать файл `.env` из шаблона:

```
cp .env.example .env
```

3. Открыть `.env` и заполнить значения. Для разработки: `DJANGO_DEBUG=1`, свой пароль в `DB_PASSWORD`. Сгенерировать секретный ключ:

```
python -c "import secrets; print(secrets.token_urlsafe(50))"
```

4. Собрать образы и запустить контейнеры:

```
docker compose up --build
```

5. Открыть в браузере `http://localhost:8000`.

При каждом запуске контейнера `web` автоматически выполняются миграции и сбор статики. Остановить: `Ctrl+C`.

## Запуск для production

1. Подготовить `.env`: `DJANGO_DEBUG=0`, длинный случайный `DJANGO_SECRET_KEY`, надёжный `DB_PASSWORD`, в `DJANGO_ALLOWED_HOSTS` указать домен или IP сервера.
2. Запустить контейнеры в фоне:

```
docker compose up -d --build
```

3. Проверить состояние и логи:

```
docker compose ps
docker compose logs -f web
```

4. Остановить:

```
docker compose down
```

Данные при этом сохраняются в томах. Команда `docker compose down -v` удаляет тома вместе с данными, использовать её нужно осторожно.

Для боевого сервера обычно ставят перед приложением обратный прокси (например, nginx) с HTTPS. Порт 8000 в этом случае наружу открывать не нужно.

## Тома (volumes)

| Том | Что хранит |
|---|---|
| `postgres_data` | файлы базы данных PostgreSQL |
| `static_data` | собранные статические файлы (`/app/staticfiles`) |
| `uploaded_data` | файлы JSON/XML (`/app/data_files`) |

## Статические файлы

При старте контейнера выполняется `python manage.py collectstatic --noinput`, файлы собираются в `STATIC_ROOT` (`staticfiles/`). Отдаёт их WhiteNoise, поэтому отдельный веб-сервер для статики не нужен.

## Перенос данных из SQLite в PostgreSQL

Данные из старой версии (файл `db.sqlite3`) переносятся скриптом `migrate_sqlite_to_postgres.sh`.

Что делает скрипт:

1. выгружает данные приложения из SQLite в `data.json` (`manage.py dumpdata`);
2. очищает таблицы в PostgreSQL (`manage.py flush`);
3. копирует `data.json` в контейнер `web`;
4. загружает данные в PostgreSQL (`manage.py loaddata`).

Как запустить:

1. Положить `db.sqlite3` в корень проекта (рядом с `manage.py`).
2. Установить зависимости локально и активировать виртуальное окружение:

```
python -m venv venv
source venv/Scripts/activate
pip install -r requirements.txt
```

3. Запустить контейнеры:

```
docker compose up -d
```

4. Запустить скрипт и подтвердить ввод `y`:

```
bash migrate_sqlite_to_postgres.sh
```

Скрипт читает `db.sqlite3`, но не изменяет его. Данные в PostgreSQL перед загрузкой удаляются.

Проверка результата: количество записей в SQLite и PostgreSQL должно совпадать.

```
python -c "import sqlite3; print(sqlite3.connect('db.sqlite3').execute('SELECT COUNT(*) FROM stamps_stamp').fetchone()[0])"
docker compose exec db sh -c 'psql -U $POSTGRES_USER -d $POSTGRES_DB -t -c "SELECT COUNT(*) FROM stamps_stamp;"'
```

## Полезные команды

Проверить, что используется PostgreSQL:

```
docker compose exec web python manage.py shell -c "from django.db import connection; print(connection.vendor)"
```

Резервная копия базы:

```
docker compose exec db sh -c 'pg_dump -U $POSTGRES_USER $POSTGRES_DB' > backup.sql
```

Применить миграции вручную:

```
docker compose exec web python manage.py migrate
```

Создать администратора:

```
docker compose exec web python manage.py createsuperuser
```

## Функционал

- форма добавления марки с выбором места сохранения: файл JSON, файл XML или база данных;
- проверка на дубликаты при сохранении в БД с сообщением пользователю;
- просмотр данных из файлов JSON/XML или из БД;
- AJAX-поиск по текстовым полям для данных из БД;
- редактирование (с проверкой значений) и удаление записей в БД;
- интерфейс на Bootstrap.