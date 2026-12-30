# Tunnelist для macOS

[Скачать для Mac](https://github.com/cherdantsew/tunnelist/releases/latest) · [Как помочь](CONTRIBUTING.md) · [English](README.md)

Tunnelist позволяет включать SSH-туннели из строки меню Mac. Если для работы с базой, Grafana и JupyterLab вы держите открытыми несколько вкладок с `ssh -L`, сохраните эти подключения один раз. Потом можно включать их по отдельности или запускать всю папку сразу. За соединение отвечает встроенный в macOS клиент OpenSSH.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/tunnelist-dark.png">
  <img src="docs/images/tunnelist.png" alt="Пример с пятью туннелями на двух серверах. Grafana и JupyterLab подключены, остальные выключены.">
</picture>

## Установка

Готовая сборка подходит для **Mac с Apple Silicon и macOS 14 или новее**. В [последнем релизе](https://github.com/cherdantsew/tunnelist/releases/latest) скачайте архив с окончанием `macOS-arm64.zip`, распакуйте и перенесите `Tunnelist.app` в «Программы».

У сборки локальная подпись ad hoc. Она не проходила нотариализацию Apple, поэтому macOS может заблокировать первый запуск. Можно также [собрать приложение самостоятельно](#сборка-из-исходников).

Чтобы проверить архив, скачайте в ту же папку `SHA256SUMS.txt` из этого релиза и выполните в ней команду `shasum -a 256 -c SHA256SUMS.txt`. Рядом с именем ZIP должно появиться `OK`.

## Первый туннель

Пусть на сервере работает Grafana на порту 3000, а на вашем Mac этот порт уже занят. Пробросьте Grafana на свободный локальный порт 13000.

1. Нажмите **Add Server**. Введите адрес, имя пользователя и порт вашего SSH-сервера. Выберите ключ через **Choose Key**, проверьте доступ кнопкой **Test SSH Connection** и нажмите **Save Server**.
2. Нажмите **New Tunnel**, укажите имя Grafana, выберите сервер и заполните поля по первой строке таблицы.
3. Нажмите **Save Tunnel** и включите туннель. Кнопка **Open** откроет `http://localhost:13000`.

| Сервис | Local bind host | Local port | Remote host | Remote port |
| --- | --- | --- | --- | --- |
| Grafana на SSH-сервере | `127.0.0.1` | `13000` | `127.0.0.1` | `3000` |
| PostgreSQL за SSH-сервером | `127.0.0.1` | `15432` | `db.internal` | `5432` |

В **Remote host** указывайте адрес, доступный с SSH-сервера. Для PostgreSQL замените `db.internal` на внутренний адрес базы и подключите клиент на Mac к `127.0.0.1:15432`. Кнопка **Open** предназначена для веб-сервисов.

Если локальный порт занят, Tunnelist по возможности покажет занявший его процесс. Для веб-сервисов можно включить **Use a random free local port on every connect**. При каждом подключении Tunnelist выберет свободный порт и подставит его в URL, сохранив путь. Для клиента базы данных удобнее оставить постоянный порт.

## Настройки и ключи

Tunnelist хранит настройки в `~/Library/Application Support/tunnelist/config.json`. В файле есть адреса, имена пользователей и пути к ключам. Сами ключи остаются в исходных файлах.

**Export Config** убирает пути к ключам, но сохраняет сведения о серверах. **Import Config** заменяет текущую конфигурацию. После переноса на другой Mac выберите ключ заново для каждого сервера. [Подробнее о безопасности](SECURITY.md).

## Сборка из исходников

Понадобятся macOS и Swift 6.2 или новее. Внешних зависимостей у пакета нет.

```sh
git clone https://github.com/cherdantsew/tunnelist.git
cd tunnelist
swift run Tunnelist
```

Команда `./scripts/package-app.sh` соберёт приложение в `dist/Tunnelist.app`.

## Как помочь

[Сообщите об ошибке или предложите улучшение](https://github.com/cherdantsew/tunnelist/issues/new/choose). Можно писать по-русски или по-английски. Для первого вклада подойдут [небольшие задачи](https://github.com/cherdantsew/tunnelist/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22). Перед отправкой изменений прочитайте [инструкцию для участников](CONTRIBUTING.md).

Если Tunnelist пригодился, поставьте звезду на GitHub. Так проект будет проще найти снова.

[Лицензия MIT](LICENSE)
