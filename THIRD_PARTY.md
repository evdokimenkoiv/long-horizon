# Компоненты и ресурсы

## Прилавок и покупатели 0.33

`art/map/market-stall.png` и `art/map/market-family.png` созданы встроенным ImageGen 20 ноября 2026 года для проекта. Это оригинальные PNG 1254×1254 с прозрачным фоном; Godot уменьшает их до 512 px при импорте и строит mipmaps. Еду и полосы покупок добавляет игра из фактического отчёта. Иллюстрации не содержат данных из сторонних фотографий или реальных семей.

<details>
<summary>Точные запросы к ImageGen</summary>

Прилавок:

```text
Create a SINGLE isolated production-ready 2D game sprite for a warm colorful economic strategy for teens. Transparent background. A compact charming wooden farmers market stall seen straight-on in slight 3/4 isometric view, striped terracotta and cream cloth canopy, sturdy honey wood, EMPTY counter and EMPTY lower display shelf clearly visible (the game adds food separately). No vendor, no people, no crates of goods, no food, no signs or text. Rich polished hand-painted cartoon illustration, confident dark teal outlines, warm sunlight, rounded inviting shapes, not infantile, not pixel art, readable silhouette when displayed 90 px wide. Entire sprite in frame with 8 percent transparent padding, no ground rectangle, no background, no cast shadow outside its own footprint. Centered composition, square image.
```

Покупатели:

```text
Create a SINGLE isolated production-ready 2D character-group game sprite for a warm colorful economic strategy for teens. Transparent background. A friendly young adult woman wearing a simple teal jacket and ochre trousers, standing beside a teenager in a coral hoodie, both heading slightly toward the LEFT as market customers, faces curious and expectant, subtle neutral smiles, not celebrating. The adult holds one large clearly EMPTY wicker shopping basket at waist height toward the left, open top visible. Whole bodies with feet, no cropping, ample transparent margin. Refined hand-painted cartoon style with confident dark teal outlines, warm golden lighting, rounded readable shapes; tasteful contemporary storybook game art, not childish chibi, no text, no logos, no background, no extra objects, no food, no coins. Strong clean silhouette that remains readable at 100px tall, portrait composition within a square canvas.
```

</details>

## Движок и общие ресурсы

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

## Заставка 0.32

Пять иллюстраций в [art/intro](art/intro) созданы встроенным ImageGen для этого проекта. Горизонтальные сцены `seed.png`, `bridge.png` и `city.png` изображают росток, доставку урожая и общий ужин. `bridge-portrait.png` и `city-portrait.png` получены как отдельные вертикальные композиции соответствующих сцен. Движение камеры, смена света, течение воды и переходы выполняются кодом игры.

<details>
<summary>Промпты иллюстраций</summary>

Общая часть запроса для трёх горизонтальных сцен

```text
Use case: illustration-story. Asset type: original opening-film background for the teen-friendly economic strategy Long Horizon. Create one beautiful standalone wide landscape 3:2 cinematic illustration, 1536 by 1024 if available. Cohesive visual language: hand-painted 2D animated feature film, rich gouache, elegant crisp shapes with subtle grain, sophisticated storybook cartoon for teenagers, atmospheric perspective, gorgeous cinematic light, teal, warm apricot, terracotta and gold, charming believable humans with natural faces and hands.
```

| Файл | Сцена |
| --- | --- |
| seed.png | The beginning of prosperity. Close-up of two gently cupped youthful hands holding rich earth and a beautiful small glowing green seedling with two leaves. The earth is shaped like a tiny rounded hill, a few golden wheat ears at the side. Behind, soft sweeping turquoise hills and ochre fields just after sunrise, sun rays through huge peach clouds. The hands and sprout dominate the central 28% of the canvas width, at 55% canvas height. Emotion: someone choosing to grow something. Wonder and possibility. |
| bridge.png | Connecting people with the harvest. An expressive young adult farmer in a red-orange jacket leads a charming teal little farm lorry laden with golden grain and orange pumpkins towards the viewer across an elegant stone arch bridge over a turquoise river. A friend waves welcomingly on the near side. On the distant hill a small windmill and productive golden fields, on the near bank a red awning market. The main lorry and two people fit comfortably within the central 30% of the canvas width. Big cinematic depth, low eye-level perspective, soft foreground leaves, a sweeping sunlit road. Warm afternoon, shared achievement. |
| city.png | The prosperity of an entire town. A magical blue-hour coastal town with tall, beautiful ochre and terracotta houses stepping up the hill around a welcoming cobbled street. A long wooden table full of bread, fruit and simple dinner leads from the centre foreground into the middle distance, where neighbours, young people and families with varied skin tones share a meal. The central table and happy gathering fit within the middle 32% of canvas width. On both sides, glowing amber shop windows, warm glowing street lanterns and little golden strings of bulbs, small lush balcony plants, an elegant lighthouse in the distant harbour. The sky is a luminous indigo and peach dusk with a delicate crescent moon. Big readable silhouettes, gentle magic in the light, the visual idea is a country everyone wants to belong to. Eye-level human viewpoint. |

Завершающая часть общего запроса

```text
The film runs full-screen horizontally and vertically: compose the central story within the middle third horizontally, keep the very top 12% mostly sky and clouds, surrounding edges are beautiful scenery. It should be richly art-directed yet instantly readable on a small phone. One moment, one image. No words, no letters, no logo, no UI, no diagrams, no game screenshots, no isometric view, no panel borders. This is a fresh painted cinematic story about creation, cooperation and flourishing.
```

Для вертикальных кадров изображение соответствующей горизонтальной сцены передано как `edit target and style reference`.

```text
Recompose this exact cinematic story into a tall portrait image, 9:16 vertical for the outer screen of a folding phone. Keep the truck with its smiling red-jacketed driver coming across the stone bridge, and the waving market seller, the golden harvest, the turquoise river, the same beautiful painted style, same lighting and palette. In portrait framing the welcoming seller stands in the centre-right middle distance, behind and alongside the truck, so BOTH people and most of the teal truck fit in the middle 70% of the tall image. The truck is the main central focal point slightly below centre. Use sky and sweeping fields at the top and bridge cobbles at bottom to extend the composition. One original cinematic frame, no UI or letters.
```

```text
Recompose this exact cinematic story into a tall portrait illustration, 9:16 for the outer screen of a folding phone. Preserve the magical blue-hour seaside town, warmly lit amber windows and garland of bulbs, neighbourly communal dinner with bread and apples, painterly animated-film style, same palette, expressive beautiful characters. Compose the lively table vertically down the frame, a friendly teen with dark hair on the left side and a friendly teen with curly hair on the right side, both near the middle of the image, with other happy neighbours further back. Keep their faces and the warm hearth-like lantern as the portrait's central focal group in the middle 70% of the image width. Let the curving steep town buildings and indigo-peach sky rise above and behind them. Upper 22% of frame is mostly twilight sky for the game's title later, bottom 23% is the tabletop with bread and fruit for buttons later. No text, no UI, no panels.
```

</details>
