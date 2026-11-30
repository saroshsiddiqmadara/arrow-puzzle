"""Build Play Console translation import files.

Play's importer expects a CSV with exactly these headers:
    locale,title,short_description,full_description

Two files are produced:
  store/translations.csv             quoted, keeps paragraph breaks (preferred)
  store/translations-single-line.csv same content flattened to one line per
                                     field, for importers that choke on
                                     embedded newlines

Limits enforced here: title <= 30, short_description <= 80,
full_description <= 4000 characters per locale.

Run: python3 tool/make_translations.py
"""

import csv
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

SHORT_EN = "Arrow puzzle brain game: 1,000 levels, daily challenge, live 1v1 races."

EN_FULL = """An arrow can only leave the board when its path to the edge is clear. Find the order, clear the grid, keep your hearts.

Arrow Girls: Beauty Puzzle is a calm, one-thumb logic game on a pretty, uncluttered board — a thousand levels that keep the rule feeling new. No ads, no in-app purchases, no sign-up. Just you, the grid, and the next move.

HOW IT PLAYS
Tap an arrow and it slides off the board — but only if its lane is open. Tap a blocked one and you lose a heart. Clear every arrow to finish, with three hearts per attempt.

• Three stars for a clean clear
• A gold crown for a flawless first try
• Hints when a lane is hard to spot
• Undo when a tap was a guess
• One revive when you need a second chance

1,000 LEVELS ACROSS 10 WORLDS
Boards grow from 4×4 to 9×9, so the difficulty climbs with you. Every tenth level is a shaped board — diamond, cross, ring, heart, skull, crown, star. Every level is generated backwards from a working solution, so no board can dead-end. Stars, crowns and your best time are saved for every level.

A NEW PUZZLE EVERY DAY
The daily challenge is a 6×6 board seeded from the date, so every player gets the same one. Solve it to keep your streak alive, see the month at a glance, and beat your own best run.

DAILY REWARDS THAT ADD UP
Collect on the way in: 20, 30, 40, 50, 60, 70, then 120 coins on day seven, with free hints along the way. Miss a day and the ladder restarts. Want a nudge? Switch on the optional evening reminder.

RACE A REAL PERSON, LIVE
Online 1v1 puts you and another player on the identical board at the same moment. Watch their progress tick while you clear yours — first to finish wins. Quick match pairs you in seconds, or share a six-digit code and play a friend. Want to warm up alone? A practice race against a bot runs the same board, clearly labelled as practice.

MADE FOR A QUIET MINUTE
A warm paper palette, soft motion and haptics instead of noise. Rounds take about two minutes — the game you open in a queue, on a commute, or before sleep.

BUILT TO RESPECT YOU
• No ads, ever
• No in-app purchases
• No account, no email
• Works fully offline — only duels need a connection
• Progress saved on your device
• Small download, no background drain

WHY IT STICKS
Every board is solvable, every tap is fair, and the last move was always there.

Arrow Girls: Beauty Puzzle is a logic puzzle about order, patience, and the quiet satisfaction of an empty grid."""

ROWS = [
    ("en-US", "Arrow Girls: Beauty Puzzle", SHORT_EN, EN_FULL),

    ("de-DE",
     "Arrow Girls: Pfeilrätsel",
     "Pfeilpuzzle mit 1.000 Leveln, Tagesrätsel und Live-1v1-Duellen.",
     """Ein Pfeil verlässt das Feld nur, wenn der Weg zum Rand frei ist. Finde die richtige Reihenfolge, räume das Gitter und behalte deine Herzen.

Arrow Girls: Beauty Puzzle ist ein ruhiges Logikspiel für eine Hand — auf einem aufgeräumten, hübschen Feld, mit tausend Leveln, die die eine Regel immer neu wirken lassen. Keine Werbung, keine In-App-Käufe, keine Anmeldung. Nur du, das Gitter und der nächste Zug.

SO WIRD GESPIELT
Tippe einen Pfeil an, und er gleitet vom Feld — aber nur, wenn seine Spur frei ist. Bei einem blockierten Pfeil verlierst du ein Herz. Räume alle Pfeile, um das Level zu beenden, mit drei Herzen pro Versuch.

• Drei Sterne für ein sauberes Level
• Eine goldene Krone für den ersten Versuch ohne Fehler
• Hinweise, wenn eine Spur schwer zu sehen ist
• Rückgängig, wenn ein Tipp geraten war
• Ein Wiederbeleben, wenn du eine zweite Chance brauchst

1.000 LEVEL ÜBER 10 WELTEN
Die Felder wachsen von 4×4 bis 9×9, die Schwierigkeit steigt mit dir. Jedes zehnte Level ist ein geformtes Feld — Raute, Kreuz, Ring, Herz, Schädel, Krone, Stern. Jedes Level wird rückwärts aus einer funktionierenden Lösung erzeugt, kein Feld kann in einer Sackgasse enden. Sterne, Kronen und deine Bestzeit werden für jedes Level gespeichert.

JEDEN TAG EIN NEUES RÄTSEL
Das Tagesrätsel ist ein 6×6-Feld, das aus dem Datum erzeugt wird — alle Spieler bekommen dasselbe. Löse es, halte deine Serie am Leben, sieh den Monat auf einen Blick und schlage deine eigene Bestzeit.

TÄGLICHE BELOHNUNGEN
Beim Öffnen abholen: 20, 30, 40, 50, 60, 70 und am siebten Tag 120 Münzen, unterwegs mit Gratis-Hinweisen. Ein verpasster Tag setzt die Leiter zurück. Möchtest du eine Erinnerung? Schalte den optionalen Abend-Hinweis ein.

SPIELE LIVE GEGEN ECHTE MENSCHEN
Im Online-1v1 spielen du und ein anderer Spieler gleichzeitig dasselbe Feld. Sieh zu, wie der Fortschritt der anderen Person wächst, während du deine Pfeile räumst — wer zuerst fertig ist, gewinnt. Der Schnellstart findet in Sekunden einen Gegner, oder teile einen sechsstelligen Code und spiele mit einer Freundin oder einem Freund. Lieber allein aufwärmen? Ein Übungslauf gegen einen Bot nutzt dasselbe Feld und ist klar als Übung gekennzeichnet.

FÜR EINE STILLE MINUTE
Warme Papiertöne, sanfte Bewegung und Haptik statt Lärm. Eine Runde dauert etwa zwei Minuten — das Spiel für die Warteschlange, den Arbeitsweg oder vor dem Schlafen.

RESPEKTVOLL GEBAUT
• Keine Werbung, niemals
• Keine In-App-Käufe
• Kein Konto, keine E-Mail
• Funktioniert komplett offline — nur Duelle brauchen eine Verbindung
• Fortschritt bleibt auf deinem Gerät
• Kleiner Download, kein Hintergrundverbrauch

WARUM ES BLEIBT
Jedes Feld ist lösbar, jeder Tipp ist fair, und der letzte Zug war immer schon da.

Arrow Girls: Beauty Puzzle ist ein Logikrätsel über Ordnung, Geduld und die stille Freude an einem leeren Gitter."""),

    ("fr-FR",
     "Arrow Girls : Flèches & Beauté",
     "Jeu de flèches : 1 000 niveaux, défi quotidien et duels 1v1 en direct.",
     """Une flèche ne quitte la grille que si son chemin vers le bord est libre. Trouvez l'ordre, videz la grille, gardez vos cœurs.

Arrow Girls : Beauty Puzzle est un jeu de logique calme, jouable à un doigt, sur une grille épurée et jolie — mille niveaux qui renouvellent sans cesse une seule règle. Sans publicité, sans achats intégrés, sans inscription. Juste vous, la grille et le prochain coup.

COMMENT JOUER
Touchez une flèche : elle glisse hors de la grille, mais seulement si sa voie est libre. Touchez une flèche bloquée et vous perdez un cœur. Videz toutes les flèches pour terminer, avec trois cœurs par tentative.

• Trois étoiles pour un niveau réussi sans faute
• Une couronne dorée pour un premier essai parfait
• Des indices quand une voie est difficile à voir
• Annuler quand un toucher était un pari
• Une renaissance quand il vous faut une seconde chance

1 000 NIVEAUX DANS 10 MONDES
Les grilles passent de 4×4 à 9×9, la difficulté monte avec vous. Un niveau sur dix est une grille en forme — losange, croix, anneau, cœur, crâne, couronne, étoile. Chaque niveau est généré à rebours depuis une solution valide : aucune grille ne peut se retrouver bloquée. Étoiles, couronnes et meilleur temps sont enregistrés pour chaque niveau.

UN NOUVEAU PUZZLE CHAQUE JOUR
Le défi quotidien est une grille 6×6 calculée à partir de la date : tous les joueurs ont la même. Résolvez-le pour garder votre série, voir le mois d'un coup d'œil et battre votre record.

DES RÉCOMPENSES QUOTIDIENNES
À récupérer en ouvrant le jeu : 20, 30, 40, 50, 60, 70 puis 120 pièces le septième jour, avec des indices gratuits en chemin. Un jour manqué et l'échelle repart de zéro. Envie d'un rappel ? Activez le rappel du soir, facultatif.

AFFRONTEZ UNE VRAIE PERSONNE, EN DIRECT
Le 1v1 en ligne place deux joueurs sur une grille identique au même instant. Regardez la progression de l'autre pendant que vous videz la vôtre — le premier à finir gagne. La partie rapide trouve un adversaire en quelques secondes, ou partagez un code à six chiffres et jouez avec un ami. Envie de vous échauffer seul ? Une course d'entraînement contre un bot utilise la même grille et est clairement indiquée comme entraînement.

PENSÉ POUR UNE MINUTE CALME
Une palette papier chaleureuse, des animations douces et du retour haptique au lieu du bruit. Une partie dure environ deux minutes — le jeu qu'on ouvre dans une file d'attente, dans les transports ou avant de dormir.

CONÇU POUR VOUS RESPECTER
• Aucune publicité, jamais
• Aucun achat intégré
• Aucun compte, aucun e-mail
• Fonctionne entièrement hors ligne — seuls les duels demandent une connexion
• Progression enregistrée sur votre appareil
• Téléchargement léger, aucune consommation en arrière-plan

POURQUOI ON RESTE
Chaque grille a une solution, chaque toucher est juste, et le dernier coup était là depuis le début.

Arrow Girls : Beauty Puzzle est un jeu de logique sur l'ordre, la patience et la satisfaction discrète d'une grille vide."""),

    ("es-ES",
     "Arrow Girls: Puzles y Belleza",
     "Puzle de flechas: 1.000 niveles, reto diario y duelos 1v1 en vivo.",
     """Una flecha solo sale del tablero cuando su camino hasta el borde está libre. Encuentra el orden, despeja la cuadrícula y conserva tus corazones.

Arrow Girls: Beauty Puzzle es un juego de lógica tranquilo, para una sola mano, sobre un tablero bonito y ordenado: mil niveles que mantienen viva una única regla. Sin anuncios, sin compras integradas y sin registro. Solo tú, la cuadrícula y el siguiente movimiento.

CÓMO SE JUEGA
Toca una flecha y se desliza fuera del tablero, pero solo si su carril está libre. Si tocas una bloqueada, pierdes un corazón. Despeja todas las flechas para terminar, con tres corazones por intento.

• Tres estrellas por un nivel limpio
• Una corona dorada por un primer intento perfecto
• Pistas cuando un carril cuesta ver
• Deshacer cuando un toque fue una apuesta
• Un revivir cuando necesitas una segunda oportunidad

1.000 NIVELES EN 10 MUNDOS
Los tableros crecen de 4×4 a 9×9, así que la dificultad sube contigo. Cada diez niveles hay un tablero con forma: rombo, cruz, anillo, corazón, calavera, corona, estrella. Cada nivel se genera al revés desde una solución válida, así que ningún tablero puede quedarse sin salida. Las estrellas, las coronas y tu mejor tiempo se guardan por nivel.

UN PUZLE NUEVO CADA DÍA
El reto diario es un tablero de 6×6 generado a partir de la fecha, así que todos los jugadores reciben el mismo. Resuélvelo para mantener tu racha, ver el mes de un vistazo y superar tu propio récord.

RECOMPENSAS DIARIAS QUE SUMAN
Recoge al entrar: 20, 30, 40, 50, 60, 70 y 120 monedas el séptimo día, con pistas gratis por el camino. Si pierdes un día, la escalera vuelve a empezar. ¿Quieres un aviso? Activa el recordatorio opcional de la tarde.

COMPITE CONTRA UNA PERSONA REAL, EN VIVO
El 1v1 en línea pone a dos jugadores en el mismo tablero al mismo tiempo. Mira avanzar a la otra persona mientras despejas el tuyo: gana quien termine antes. La partida rápida encuentra rival en segundos, o comparte un código de seis cifras y juega con alguien. ¿Prefieres calentar solo? Una carrera de práctica contra un bot usa el mismo tablero y está marcada como práctica.

PENSADO PARA UN MINUTO DE CALMA
Paleta de papel cálido, movimiento suave y vibración en lugar de ruido. Una ronda dura unos dos minutos: el juego que abres en una cola, en el transporte o antes de dormir.

HECHO PARA RESPETARTE
• Sin anuncios, nunca
• Sin compras integradas
• Sin cuenta ni correo
• Funciona totalmente sin conexión: solo los duelos necesitan internet
• El progreso se guarda en tu dispositivo
• Descarga ligera, sin consumo en segundo plano

POR QUÉ SE QUEDA
Cada tablero tiene solución, cada toque es justo y el último movimiento siempre estuvo ahí.

Arrow Girls: Beauty Puzzle es un puzle de lógica sobre el orden, la paciencia y la satisfacción silenciosa de una cuadrícula vacía."""),

    ("ru-RU",
     "Arrow Girls: Стрелки и красота",
     "Головоломка со стрелками: 1000 уровней, ежедневные задания и дуэли 1 на 1.",
     """Стрелка уходит с поля только тогда, когда путь до края свободен. Найдите порядок, очистите сетку и сохраните сердца.

Arrow Girls: Beauty Puzzle — спокойная логическая игра одной рукой на аккуратном и приятном поле: тысяча уровней, в которых одно правило каждый раз ощущается новым. Без рекламы, без встроенных покупок, без регистрации. Только вы, сетка и следующий ход.

КАК ИГРАТЬ
Коснитесь стрелки — она уезжает с поля, но только если её полоса свободна. Коснулись заблокированной — теряете сердце. Уберите все стрелки, чтобы пройти уровень; на попытку даётся три сердца.

• Три звезды за чистый проход
• Золотая корона за первый заход без ошибок
• Подсказки, когда полосу трудно заметить
• Отмена, если нажатие было наугад
• Одно возрождение, если нужен второй шанс

1000 УРОВНЕЙ В 10 МИРАХ
Поля растут с 4×4 до 9×9, сложность поднимается вместе с вами. Каждый десятый уровень — фигурное поле: ромб, крест, кольцо, сердце, череп, корона, звезда. Каждый уровень строится в обратную сторону от готового решения, поэтому тупиков не бывает. Звёзды, короны и лучшее время сохраняются для каждого уровня.

НОВАЯ ГОЛОВОЛОМКА КАЖДЫЙ ДЕНЬ
Ежедневное задание — поле 6×6, собранное из даты, поэтому у всех игроков оно одинаковое. Решите его, чтобы продлить серию, увидеть месяц целиком и побить свой рекорд.

ЕЖЕДНЕВНЫЕ НАГРАДЫ
Забирайте при входе: 20, 30, 40, 50, 60, 70, а на седьмой день — 120 монет, по пути даются бесплатные подсказки. Пропустили день — лестница начинается заново. Нужно напоминание? Включите необязательное вечернее уведомление.

ИГРАЙТЕ ПРОТИВ ЖИВОГО СОПЕРНИКА
Онлайн 1 на 1 ставит двух игроков на одинаковое поле в один момент. Смотрите, как растёт прогресс соперника, пока очищаете своё поле: побеждает тот, кто закончит первым. Быстрый матч находит противника за секунды, а шестизначный код позволяет позвать друга. Хотите размяться в одиночку? Тренировочная гонка с ботом идёт на том же поле и честно помечена как тренировка.

ДЛЯ ТИХОЙ МИНУТЫ
Тёплая бумажная палитра, мягкие движения и вибрация вместо шума. Раунд занимает около двух минут — игра для очереди, дороги или перед сном.

СДЕЛАНО С УВАЖЕНИЕМ
• Никакой рекламы
• Никаких встроенных покупок
• Без аккаунта и почты
• Полностью работает офлайн — сеть нужна только для дуэлей
• Прогресс хранится на устройстве
• Небольшая загрузка, без работы в фоне

ПОЧЕМУ ЗАДЕРЖИВАЕТСЯ
Каждое поле решаемо, каждое нажатие честно, а последний ход был на виду с самого начала.

Arrow Girls: Beauty Puzzle — логическая головоломка о порядке, терпении и тихой радости пустой сетки."""),

    ("ja-JP",
     "Arrow Girls：矢印パズル",
     "矢印パズル。1,000レベル、毎日のチャレンジ、リアルタイム1v1対戦。",
     """矢印は、端までの通り道が空いているときだけ盤面を離れられます。順番を見つけて盤面を片づけ、ハートを守りましょう。

Arrow Girls: Beauty Puzzle は、すっきりとした美しい盤面で遊ぶ、片手でできる落ち着いたロジックゲームです。1つのルールがいつでも新鮮に感じられる1,000レベルを用意しました。広告なし、アプリ内課金なし、登録なし。あなたと盤面、そして次の一手だけ。

遊び方
矢印をタップすると盤面から滑り出します。ただし、そのレーンが空いているときだけです。ふさがれた矢印をタップするとハートを1つ失います。すべての矢印を消せばクリア。1回の挑戦でハートは3つです。

・ミスなしでクリアすると星3つ
・一発でミスなくクリアすると金の王冠
・レーンが見つけにくいときはヒント
・勘でタップしたときは元に戻す
・もう一度挑みたいときは1回だけ復活

10の世界、1,000レベル
盤面は4×4から9×9へと大きくなり、難しさも一緒に上がります。10レベルごとに形のある盤面が登場します（ひし形、十字、リング、ハート、ドクロ、王冠、星）。どのレベルも完成形から逆算して作られるので、行き詰まる盤面はありません。星、王冠、ベストタイムはレベルごとに保存されます。

毎日新しいパズル
デイリーチャレンジは日付から作られる6×6の盤面で、すべてのプレイヤーが同じ問題に挑みます。クリアして連続記録を伸ばし、月の達成状況をひと目で確認し、自己的ベストを更新しましょう。

毎日もらえる報酬
起動時に受け取れます：20、30、40、50、60、70、7日目は120コイン。途中で無料ヒントも。1日空けると階段は最初からやり直しです。通知が欲しいときは、夜のリマインダー（任意）をオンにできます。

本物の相手とリアルタイム対戦
オンライン1v1では、2人のプレイヤーが同じ瞬間に同じ盤面で遊びます。自分の矢印を消しながら相手の進み具合が見られ、先に終えた方が勝ちです。クイックマッチは数秒で相手を見つけ、6桁のコードを共有すれば友だちと遊べます。1人で練習したいときは、ボットとの練習レースが同じ盤面で使えます（練習と表示されます）。

静かなひとときのために
温かい紙の色合い、やわらかな動き、音の代わりの振動。1ラウンドは約2分。待ち時間、移動中、寝る前のゲームです。

あなたを尊重する設計
・広告は一切なし
・アプリ内課金なし
・アカウントもメールも不要
・完全オフラインで動作（通信が必要なのは対戦のみ）
・進行状況は端末内に保存
・小さなダウンロード、バックグラウンド動作なし

続けたくなる理由
どの盤面も解けます。どのタップも公平です。最後の一手は、最初からそこにありました。

Arrow Girls: Beauty Puzzle は、順番と辛抱、そして盤面が空になったときの静かな満足を味わうロジックパズルです。"""),

    ("ko-KR",
     "Arrow Girls: 화살표 퍼즐",
     "화살표 퍼즐: 1,000개 레벨, 매일 도전, 실시간 1대1 대전.",
     """화살표는 가장자리까지 가는 길이 비어 있을 때만 보드를 떠납니다. 순서를 찾아 격자를 비우고 하트를 지키세요.

Arrow Girls: Beauty Puzzle은 깔끔하고 예쁜 보드에서 한 손으로 즐기는 차분한 논리 게임입니다. 하나의 규칙이 늘 새롭게 느껴지는 1,000개 레벨을 담았습니다. 광고 없음, 인앱 결제 없음, 가입 없음. 오직 당신과 격자, 그리고 다음 한 수뿐입니다.

플레이 방법
화살표를 탭하면 보드 밖으로 미끄러져 나갑니다. 단, 그 레인이 비어 있어야 합니다. 막힌 화살표를 탭하면 하트를 하나 잃습니다. 모든 화살표를 없애면 클리어이며, 도전마다 하트는 세 개입니다.

• 실수 없이 클리어하면 별 3개
• 첫 시도에 완벽하게 클리어하면 황금 왕관
• 레인이 잘 보이지 않으면 힌트
• 찍어서 눌렀다면 되돌리기
• 한 번 더 필요하면 부활 1회

10개 월드, 1,000개 레벨
보드는 4×4에서 9×9까지 커지고 난이도도 함께 올라갑니다. 열 번째 레벨마다 모양 보드가 나옵니다(다이아몬드, 십자, 링, 하트, 해골, 왕관, 별). 모든 레벨은 완성된 해답에서 거꾸로 만들어지므로 막히는 보드는 없습니다. 별, 왕관, 최고 기록은 레벨마다 저장됩니다.

매일 새로운 퍼즐
데일리 챌린지는 날짜로 만들어지는 6×6 보드라서 모든 플레이어가 같은 문제를 풉니다. 풀어서 연속 기록을 이어가고, 한 달 현황을 한눈에 보고, 자신의 최고 기록을 넘어서세요.

매일 쌓이는 보상
접속할 때 받으세요: 20, 30, 40, 50, 60, 70, 7일째에는 120코인. 가는 길에 무료 힌트도 있습니다. 하루를 놓치면 단계가 처음으로 돌아갑니다. 알림이 필요하면 저녁 알림(선택)을 켜세요.

진짜 사람과 실시간 대전
온라인 1대1은 두 플레이어가 같은 순간 같은 보드에서 겨룹니다. 내 화살표를 지우면서 상대의 진행을 지켜보고, 먼저 끝내는 쪽이 이깁니다. 빠른 대전은 몇 초 만에 상대를 찾고, 6자리 코드를 공유하면 친구와 함께할 수 있습니다. 혼자 몸을 풀고 싶다면 봇과의 연습 레이스가 같은 보드로 진행되며 연습이라고 표시됩니다.

조용한 1분을 위해
따뜻한 종이 색감, 부드러운 움직임, 소음 대신 진동. 한 판은 약 2분입니다. 줄을 서 있을 때, 이동 중에, 잠들기 전에 꺼내는 게임입니다.

당신을 존중하는 설계
• 광고는 절대 없음
• 인앱 결제 없음
• 계정도 이메일도 없음
• 완전 오프라인 동작(대전만 연결 필요)
• 진행 상황은 기기에 저장
• 작은 다운로드, 백그라운드 소모 없음

계속하게 되는 이유
모든 보드는 풀 수 있고, 모든 탭은 공정하며, 마지막 한 수는 처음부터 거기 있었습니다.

Arrow Girls: Beauty Puzzle은 순서와 인내, 그리고 격자가 비었을 때의 조용한 만족을 담은 논리 퍼즐입니다."""),

    ("zh-TW",
     "Arrow Girls：箭頭解謎",
     "箭頭益智遊戲：1,000 個關卡、每日挑戰、即時 1v1 對戰。",
     """箭頭只有在通往邊緣的路線暢通時，才能離開盤面。找出順序、清空格盤，並守住你的愛心。

Arrow Girls: Beauty Puzzle 是一款單手就能玩的平靜邏輯遊戲，盤面乾淨好看，一千個關卡讓同一條規則始終新鮮。沒有廣告、沒有應用程式內購買、不用註冊。只有你、格盤，以及下一步。

玩法
點一下箭頭，它就會滑出盤面——但前提是它的通道必須暢通。點到被擋住的箭頭就會失去一顆愛心。清空所有箭頭即可過關，每次挑戰有三顆愛心。

• 乾淨過關可得三顆星
• 第一次就零失誤可拿金色皇冠
• 通道難以辨認時使用提示
• 猜錯時可以復原
• 需要第二次機會時可以復活一次

10 個世界、1,000 個關卡
盤面從 4×4 成長到 9×9，難度也跟著提升。每十關會出現造型盤面：菱形、十字、圓環、愛心、骷髏、皇冠、星星。每個關卡都是從完成的解法反向生成，因此不會出現走不通的盤面。星數、皇冠與最佳時間都會依關卡保存。

每天一道新謎題
每日挑戰是依日期生成的 6×6 盤面，所有玩家拿到同一題。解開它來延續連續紀錄、一眼看完當月狀況，並打破自己的最佳成績。

每天累積的獎勵
進入遊戲即可領取：20、30、40、50、60、70，第七天 120 枚金幣，沿途還有免費提示。漏掉一天，階梯就會重新開始。想要提醒嗎？可以開啟晚間提醒（可選）。

與真人即時對戰
線上 1v1 會讓兩位玩家在同一時刻面對相同盤面。你清自己的箭頭時，能看到對方的進度；先完成的人獲勝。快速對戰幾秒內就能配對，或分享六位數代碼與朋友同玩。想先獨自熱身？與機器人的練習賽使用同一盤面，並清楚標示為練習。

為安靜的一分鐘而做
溫暖的紙張色調、柔和的動態，以及用震動取代聲音。一局大約兩分鐘，適合排隊、通勤或睡前。

尊重你的設計
• 絕不顯示廣告
• 沒有應用程式內購買
• 不需要帳號或電子郵件
• 完全可離線遊玩，只有對戰需要連線
• 進度保存在你的裝置
• 下載檔案小，不在背景耗電

為什麼會留下來
每個盤面都解得開，每次點擊都公平，而最後一步其實一直都在。

Arrow Girls: Beauty Puzzle 是一款關於順序、耐心，以及格盤清空時那份安靜滿足的邏輯益智遊戲。"""),
]


def flatten(text):
    out = []
    for line in text.split("\n"):
        line = line.strip()
        if not line:
            continue
        out.append(line if line.endswith((".", "。", "！", "？", "!", "?")) else line + ".")
    return " ".join(out)


def validate():
    problems = []
    for locale, title, short, full in ROWS:
        if len(title) > 30:
            problems.append(f"{locale}: title {len(title)} > 30")
        if len(short) > 80:
            problems.append(f"{locale}: short {len(short)} > 80")
        if len(full) > 4000:
            problems.append(f"{locale}: full {len(full)} > 4000")
    return problems


def write(path, rows):
    with open(path, "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f, quoting=csv.QUOTE_ALL)
        w.writerow(["locale", "title", "short_description", "full_description"])
        for r in rows:
            w.writerow(r)


def main():
    problems = validate()
    if problems:
        raise SystemExit("length problems:\n" + "\n".join(problems))

    write(os.path.join(ROOT, "store/translations.csv"), ROWS)
    flat = [(l, t, s, flatten(full)) for l, t, s, full in ROWS]
    write(os.path.join(ROOT, "store/translations-single-line.csv"), flat)

    for locale, title, short, full in ROWS:
        print(f"{locale:6} title={len(title):2} short={len(short):2} full={len(full):4}")


if __name__ == "__main__":
    main()
