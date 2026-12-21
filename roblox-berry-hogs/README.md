# Berry Hogs: стъпки до публикуване

Roblox игра „collector simulator“ по метода от видеото, с наш герой: таралеж с ягода.
Таралежите пускат ягоди → продаваш ги за монети → купуваш яйца → сливаш 3 еднакви → rebirth за по-висок множител.

`docs/preview.png` е моя визуализация на острова и менютата, не снимка от Roblox.

## 1. Първо пускане
1. Инсталирай Roblox Studio от create.roblox.com и влез с профила си.
2. Отвори `BerryHogs.rbxlx` (File → Open from File).
3. Натисни **Play**. Островът се създава при старта, затова преди Play сцената е празна.
4. Мини по ягодите на парцела, стъпи в червения кръг, отвори Egg и купи две яйца.

Предупреждението „Saving is off in this Studio session“ е нормално, докато играта не е качена.

## 2. 3D героят (по избор)
Без тази стъпка играта ползва таралеж от прости форми, който работи.
1. Studio → Import 3D → `assets/hog.glb`.
2. Преименувай внесения обект на `HogMesh` и го премести в ReplicatedStorage → Assets.
3. Ако гледа назад, смени `MeshTurn` в ReplicatedStorage → Shared → Config от 180 на 0.

## 3. Качване
1. File → Publish to Roblox. Остави играта непублична.
2. Game Settings: най-много **6 играчи** на сървър (парцелите са 6), икона `assets/icon.png`, корица `assets/thumbnail.jpg`.
3. Game Settings → Security → включи Enable Studio Access to API Services, за да тестваш записа.
4. Излез и влез отново: монетите и таралежите трябва да са същите.

## 4. Продажби
Създай артикулите в Creator Hub → Monetization и впиши номерата им (`id`) в Config. Докато `id = 0`, магазинът показва „Soon“.

| Артикул | Вид | Robux |
|---|---|---|
| 2x Cash | Pass | 199 |
| Auto-Collect | Pass | 149 |
| Handful / Bag / Vault of Coins (500 / 2 500 / 10 000) | Developer product | 25 / 79 / 199 |
| Luck Boost, 15 мин | Developer product | 49 |
| Skip Rebirth | Developer product | 99 |
| Скинове Cyber, Galaxy, Lava, Diamond, Shadow | Developer product | по 49 |

Монетите се продават за Robux, затова яйцата попадат под правилата за платени случайни предмети. В играта шансовете се виждат преди покупка, а в държави със забрана се скриват всички артикули, които влияят на яйцата.

## 5. Публикуване и пари (правила, проверени на 21.12.2026)
- **Играчи 16+:** профил на поне 2 дни, потвърдена възраст, въпросник за съдържанието. Без такса.
- **Играчи под 16:** документ за самоличност, двустепенна защита, 2 поредни месеца Roblox Plus/Premium или възстановима такса, и оценка, която изисква 100 игри от активни потребители 16+ за 60 дни.
- **Теглене:** минимум 30 000 спечелени Robux, данъчен формуляр W-8, едно теглене месечно.
- **Сметка:** похарчени Robux × 0,7 × 0,0038 $. При 100 000 Robux получаваш 266 $.

Източници: [публикуване](https://create.roblox.com/docs/production/publishing/kids-and-select), [случайни предмети](https://create.roblox.com/docs/production/monetization/paid-random-items), [DevEx](https://create.roblox.com/docs/production/monetization/developer-exchange).

## 6. Промоция
Сценариите са в `docs/tiktok.md`. Кодовете `BERRY`, `GOLDEN` и `SECRET` дават еднаква награда (500 монети и Rare). В Creator Hub → Analytics → Custom events се вижда кой код, тоест кое видео, води играчи.

## За разработка
Файлът се сглобява с `rojo build -o BerryHogs.rbxlx`. Тестове: `lune run tests/run.luau` и `lune run tests/client.luau`.
