#!/usr/bin/env bash
# Перенос данных из SQLite (db.sqlite3) в PostgreSQL, запущенный через docker compose.
# Запускать из корня проекта, при активном виртуальном окружении и запущенных контейнерах.
set -e

if [ ! -f db.sqlite3 ]; then
  echo "Файл db.sqlite3 не найден в корне проекта."
  exit 1
fi

echo "ВНИМАНИЕ: все данные в PostgreSQL будут удалены и заменены данными из SQLite."
read -r -p "Продолжить? [y/N] " answer
if [ "$answer" != "y" ]; then
  echo "Отменено."
  exit 0
fi

echo "1/4 Выгрузка данных из SQLite в data.json..."
PYTHONUTF8=1 python manage.py dumpdata stamps --indent 2 --output data.json

echo "2/4 Очистка PostgreSQL..."
docker compose exec -T web python manage.py flush --noinput

echo "3/4 Копирование data.json в контейнер..."
MSYS_NO_PATHCONV=1 docker compose cp data.json web:/tmp/data.json

echo "4/4 Загрузка данных в PostgreSQL..."
MSYS_NO_PATHCONV=1 docker compose exec -T web python manage.py loaddata /tmp/data.json

echo "Готово."