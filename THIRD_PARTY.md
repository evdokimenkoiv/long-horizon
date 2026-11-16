# Компоненты и ресурсы

Движок: **Godot Engine 4.7.2**, лицензия MIT. Официальные сведения и текст лицензии: https://godotengine.org/license/.

Движок скачивается отдельно с официального адреса и не хранится в Git-репозитории. При распространении собранного приложения необходимо сохранить уведомления Godot и входящих в сборку компонентов согласно их лицензиям.

Иллюстрация острова в `art/atlas-island.png` создана для проекта с помощью ImageGen. Значки строек — SVG проекта. Надписи, выбор районов, индикаторы и элементы управления рисуются игрой поверх карты.

С версии 0.27 интерфейс и карта используют встроенный [Inter](https://github.com/rsms/inter) с кириллицей и латиницей. Файл шрифта взят из [Google Fonts](https://github.com/google/fonts/tree/0b58fb370093f9a9f4ff785d94405710b79de67c/ofl/inter). Copyright 2020 The Inter Project Authors. Текст лицензии SIL Open Font License 1.1 находится в [art/fonts/OFL.txt](art/fonts/OFL.txt) и входит в сборку.

Для версии 0.26 встроенный ImageGen создал три иллюстрации на прозрачном фоне. Игра использует их на карточках действий и на острове. Текстуры сохранены в `art/map/` в размере 384 × 256.

<details>
<summary>Запросы для иллюстраций</summary>

Общая часть каждого запроса

> A single game inventory illustration for the action cards of a warm, sunlit island-building strategy game. Hand-inked European coastal storybook style: bold deep petrol contour, gouache color blocks, strong silhouette, restrained highlights, one coherent object seen from a three-quarter side view, facing right. Friendly, not babyish. No type, lettering, numerals, faces, UI frame, or badge. Close-cropped, centered, landscape 3:2 composition, object occupies 85% of width, generous transparent margin all around. Readable at just 66 pixels wide. True transparent background, no shadow rectangle or backdrop.

| Файл | Описание после общей части |
|---|---|
| harvest-truck.png | A mint-teal vintage farm delivery lorry carrying two chunky open crates piled with golden grain and red apples. Sunlit cream fenders, dark wheels, orange hubcaps. The truck is the entire subject. |
| power-station.png | A compact coastal electric generating station on a single tiny base, honey-colored walls, terracotta roof, one tall cream-and-coral striped chimney and a clearly visible golden lightning-bolt emblem on its wall. No smoke, no wind turbine, no people. |
| grain-boat.png | A small teal and terracotta coastal cargo boat, its open deck stacked with two golden grain crates, cream wheelhouse, one tiny pennant and a short curved turquoise wake. A broadside three-quarter view toward the right, wide hull, no large sails, no ocean background. |

</details>
