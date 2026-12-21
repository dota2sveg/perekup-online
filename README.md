# Perekup Online — GitHub Pages

Готовая к публикации сборка для GitHub Pages. Главный файл `index.html` уже находится в корне.

## Состав архива
- `index.html` — игра (последняя загруженная версия, код сохранён без изменений)
- `manifest.webmanifest` — манифест веб-приложения (PWA)
- `sw.js` — Service Worker с обновлением `index.html` по стратегии network-first
- `icons/` — оптимизированные иконки `icon-180.png`, `icon-192.png`, `icon-512.png`
- `.nojekyll` — отключает лишнюю обработку Jekyll на GitHub Pages

## Как опубликовать на GitHub Pages
1. Создайте новый репозиторий на GitHub (например, `perekup-online`).
2. Распакуйте архив и загрузите **всё содержимое** (файлы и папку `icons/`) прямо в корень репозитория:
   `index.html`, `manifest.webmanifest`, `sw.js`, `.nojekyll`, `icons/`.
   Не загружайте общую папку-обёртку, иначе GitHub Pages не найдёт `index.html`.
3. Перейдите в репозитории: **Settings → Pages**.
4. В разделе **Build and deployment** выберите **Deploy from a branch**.
5. Укажите Branch: `main`, Folder: `/ (root)` и нажмите **Save**.
6. Через 1–2 минуты игра откроется по адресу:
   `https://<ВАШ-ЛОГИН>.github.io/<ИМЯ-РЕПОЗИТОРИЯ>/`

## Установка на телефон
- **iPhone (Safari):** откройте ссылку → «Поделиться» → «На экран „Домой“».
- **Android (Chrome):** откройте ссылку → меню → «Установить приложение».

## Примечание
- В игре используются внешние CDN (Tailwind CSS, Three.js, Supabase JS, Google Fonts), поэтому для полной загрузки требуется интернет.
