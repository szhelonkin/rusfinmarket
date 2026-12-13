# Rusfinmarket — итоги торгов на Мосбирже

Небольшое Rails-приложение, которое показывает итоги торгов BTC на рынке
цифровых валют, золота GLD/RUB на валютном рынке и фьючерсов срочного рынка
Московской биржи (MOEX) за выбранную дату, графики цены за период, параметры
контрактов, а также доску опционов с графиком цены базового актива и оценкой
справедливой цены.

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
Страницы «Фьючерсы» и «Опционы» доступны по адресам http://localhost:3000/futures
и http://localhost:3000/options.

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
- `app/services/moex/gold_results.rb` — дневные итоги золота `GLDRUB_TOM`
  на валютном рынке (`/iss/history/engines/currency/markets/selt/...`), борд `CETS`.
- `app/services/moex/trading_result.rb` и `app/services/moex/candle.rb` —
  общие структуры строки итогов и дневной свечи для обоих рынков.
- `app/services/moex/digital_currency_candles.rb` — дневные свечи OHLCV за период
  (`/candles.json`, `interval=24`) для графика BTC.
- `app/services/moex/currency_candles.rb` — дневные свечи валютного рынка
  для графика золота.
- `app/helpers/candle_chart_helper.rb` — серверный SVG-график: свечи цены и
  столбцы оборота, без внешних JS-библиотек.
- `app/controllers/trading_results_controller.rb` — выбирает дату, при
  отсутствии данных за выходной/праздник откатывается к предыдущему торговому дню;
  также принимает инструмент и период графика (7/30/90 дней).
- `app/views/trading_results/index.html.erb` — страница с формой, таблицей итогов
  и графиком истории.
- `app/services/moex/future_results.rb` — дневные итоги фьючерсов срочного рынка
  (`/iss/history/engines/futures/markets/forts/...`), борд `RFUD`; постранично
  собирает все контракты и оставляет только торговавшиеся.
- `app/services/moex/future_contract.rb` — спецификация контракта и текущие
  котировки: экспирация, лот, шаг цены, гарантийное обеспечение, бид/оффер.
- `app/services/moex/future_candles.rb` — дневные свечи фьючерсного контракта.
- `app/services/moex/trading_schedule.rb` — расписание сессий срочного рынка
  (`/iss/engines/futures.json`) и текущий статус: открыты торги или закрыты,
  активная сессия и ближайшее открытие.
- `app/controllers/futures_controller.rb` — страница «Фьючерсы»: дата торгов,
  выбор контракта, период графика (30/90/180 дней), статус и расписание торгов,
  сводка, параметры контракта и таблица самых ликвидных контрактов дня.
- `app/services/moex/option_*.rb` — опционы срочного рынка: список базовых
  активов, торгуемые серии, доска Call/Put и объёмы по серии.
- `app/services/moex/underlying_candles.rb` — дневные свечи базового актива
  опционной серии: фьючерсы (`forts`), спотовые акции и индексы.
- `app/services/moex/option_pricer.rb` — оценка справедливой цены опциона:
  Black–76 для фьючерсов и Black–Scholes для спота, историческая волатильность.
- `app/controllers/options_controller.rb` — страница «Опционы»: выбор базового
  актива и серии, период графика (30/90/180 дней), сводка по страйкам,
  график цены базового актива, доска Call/Put с модельной ценой и карта
  открытых позиций.

Данные: [MOEX ISS API](https://iss.moex.com/iss/engines/stock/markets/digital/securities.json).
Рынок цифровых валют запущен 01.12.2026, золото `GLDRUB_TOM` торгуется
на валютном рынке (борд `CETS`). Фьючерсы и опционы —
[срочный рынок](https://iss.moex.com/iss/engines/futures/markets/forts/securities.json).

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

- ISS отдаёт историю страницами по 100 строк. Для фьючерсов сервис обходит все
  страницы, а в таблицу выводит первые 100 контрактов по обороту.
- Ликвидность BTC на старте низкая, поэтому часть полей (последняя сделка,
  оборот) может быть пустой.
- Статус «Торги открыты/закрыты» рассчитывается по расписанию ISS на момент
  загрузки страницы и общий для борда `RFUD`; для обновления статуса страницу
  нужно перезагрузить.
- Справедливая цена опциона — оценка по простой европейской модели
  (Black–76 / Black–Scholes) на исторической волатильности. Она не учитывает
  дивиденды, американское исполнение и реальную кривую ставок; безрисковая
  ставка зафиксирована на уровне 16%.
- Внешних запросов, кроме ISS API, приложение не делает.
