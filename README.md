# Rusfinmarket — итоги торгов Bitcoin на Мосбирже

Небольшое Rails-приложение, которое показывает итоги торгов BTC на рынке
цифровых валют Московской биржи (MOEX) за выбранную дату, график цены
и оборота за период, а также доску опционов срочного рынка с графиком цены
базового актива.

## Стек

- Ruby 3.3.9, Rails 8.0.5
- SQLite
- Tailwind CSS 4 (tailwindcss-rails)
- Hotwire / importmap
- Minitest

## Запуск

```bash
bin/setup          # зависимости и подготовка БД
bin/dev            # веб-сервер + tailwindcss:watch
```

Откройте http://localhost:3000 — по умолчанию показывается последний торговый день.
Страница «Опционы» доступна по адресу http://localhost:3000/options.

Без watcher-а:

```bash
bin/rails tailwindcss:build
bin/rails server
```

## Тесты и линтеры

```bash
bin/rails test
bin/rubocop
```

## Как устроено

- `app/services/moex/client.rb` — минимальный JSON-клиент для ISS API MOEX.
- `app/services/moex/digital_currency_results.rb` — загружает дневную историю
  (`/iss/history/engines/stock/markets/digital/securities.json`) и оборот из
  дневных свечей для инструментов BTC на основном борде `DCTS`.
- `app/services/moex/digital_currency_candles.rb` — дневные свечи OHLCV за период
  (`/candles.json`, `interval=24`) для графика.
- `app/helpers/candle_chart_helper.rb` — серверный SVG-график: свечи цены и
  столбцы оборота, без внешних JS-библиотек.
- `app/controllers/trading_results_controller.rb` — выбирает дату, при
  отсутствии данных за выходной/праздник откатывается к предыдущему торговому дню;
  также принимает инструмент и период графика (7/30/90 дней).
- `app/views/trading_results/index.html.erb` — страница с формой, таблицей итогов
  и графиком истории.
- `app/services/moex/option_*.rb` — опционы срочного рынка: список базовых
  активов, торгуемые серии, доска Call/Put и объёмы по серии.
- `app/services/moex/underlying_candles.rb` — дневные свечи базового актива
  опционной серии: фьючерсы (`forts`), спотовые акции и индексы.
- `app/controllers/options_controller.rb` — страница «Опционы»: выбор базового
  актива и серии, период графика (30/90/180 дней), сводка по страйкам,
  график цены базового актива, доска Call/Put и карта открытых позиций.

Данные: [MOEX ISS API](https://iss.moex.com/iss/engines/stock/markets/digital/securities.json).
Рынок цифровых валют запущен 01.12.2026. Опционы —
[доска срочного рынка](https://iss.moex.com/iss/statistics/engines/futures/markets/options/assets.json).

## Сертификат MOEX

`iss.moex.com` использует сертификат от Russian Trusted Root CA (Минцифры),
которого нет в стандартном хранилище доверия. Корневой сертификат лежит в
`config/certs/russian_trusted_root_ca_pem.crt` и передаётся клиенту явно через
`ca_file` в `Net::HTTP`.

Если сертификат истечёт или изменится, скачайте актуальный:

```bash
curl -O https://gu-st.ru/content/lending/russian_trusted_root_ca_pem.crt
mv russian_trusted_root_ca_pem.crt config/certs/
```

## Ограничения

- ISS отдаёт историю страницами по 100 строк; для выборки за один день это неважно.
- Ликвидность BTC на старте низкая, поэтому часть полей (последняя сделка,
  оборот) может быть пустой.
- Внешних запросов, кроме ISS API, приложение не делает.
