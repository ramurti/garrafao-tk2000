# Garrafão: an original basketball game for the TK2000

**Garrafão** is a new basketball game for the TK2000 II Color. It has its own name, players,
court, art, sounds and code.

To learn how this kind of game works on a small machine, Atari's *Basketball* (1978) was studied.
That cartridge was used only for the study and is not in this repository (to rerun the study
tools, put your own copy at `reference/basketball.a26`). Nothing from it is copied into the game:
no graphics, no code, no sound.

**To play:** `dist/` has the tape (`garrafao.ct2`), the disk (`garrafao.dsk`) and the
instructions in Portuguese (`INSTRUCOES.txt`). Free software under the GNU GPL version 2
(`LICENSE`).

## 1. What the study found (`build/basketball.asm`)

**How it was studied:**

- The 2K cartridge was disassembled with `tools/dis2600.py`. The result reassembles with dasm to
  the same 2048 bytes (checked with `cmp`).
- It was run in `tools/vcs.py`. Screenshots are in `build/orig-sheet.png`.

**How the game works** (read in the code; the screenshots confirm only part of it):

- **Two players, one on one.** The second player is the computer or a second joystick; SELECT
  chooses which.
- **Positions.** Each player has a horizontal position and a depth (`$D6`/`$D7` and `$CD`/`$CE`).
  The depth is kept between `$5A` and `$B4`. Speed comes from a direction table, and moves happen
  on 3 frames out of 4.
- **The ball.** It has a position, a depth and a height (`$B4`, `$D0`, `$AF`):
  - Dribbling makes the height go up and down.
  - A shot is an arc taken from a height table (`$F797`) with horizontal and depth steps.
  - The ball is clamped to the court's edges.
- **A basket counts** when the ball comes down with its depth between `$78` and `$96` and its
  height between `$36` and `$46`. It is worth 2 points, added in BCD (decimal) to `$89`/`$8A`.
  The ball then goes to the other player at the centre.
- **Steals.** A player who touches the one with the ball while the ball is low takes it. After a
  steal there is a short pause (`$C4`).
- **The computer.** It moves toward the ball or the opponent at moments chosen by masks of the
  frame counter. Its speed mask (`$EF`) changes after each basket, so the score evens out.
- **The clock.** 4:00 in BCD (`$87`/`$88`), one second every 64 frames.
- **Sound.** Two short effects: the bounce and the basket.

**What is worth keeping** (common to any basketball game): one on one with a depth axis,
dribbling, a jump shot with an arc, steals, and a computer that keeps the score close.

**What Garrafão adds:**

- 3-point shots.
- Misses that hit the rim and bounce, and rebounds.
- Bigger players with animation (running, dribbling, jumping).
- Three computer levels.
- Two players on one keyboard.
- A shot clock.
- A title screen and music.

## 2. The plan (one step at a time; each one tested in the emulator and shown before the next)

| Step | What it delivers | How it is tested | Status |
|---|---|---|---|
| 0 | Study of the original, mock-ups of the court | `cmp` identical; `build/layouts.png` | **done** |
| 1 | The court and the scoreboard drawn on the TK2000 (the chosen layout and colours) | emulator screenshot vs the mock-up | **done** (`build/shot.png`) |
| 2 | One player who runs in 8 directions with depth, animated; keyboard | screenshots; frames per second measured | **done** (`build/step2.png`, 28 frames/s) |
| 3 | The ball: dribble, jump shot with an arc, the rim, basket or miss, rebound; the bounce sound | a Python model of the arc vs the 6502 version, position by position | **done** (`tools/testball.py`: 300 shots x 150 frames, 0 differences; `build/step3-seq.png`, `build/step3-miss.png`, `build/dribble.wav`) |
| 4 | The second player and the computer (3 levels); steals; possession after a basket | scripted games in the emulator | **done** (`build/step4-seq.png`, `build/step4-block.png`; 2 minutes of play with no crash; 30 frames/s) |
| 5a | The menu (1 or 2 against 2, 2 or 4 minutes), the game clock, the 3-point line, the shot clock, the end of the game | full games in the emulator | **done** (`build/step5a.png`; a 2-minute game to the end and back to the menu; 3 points checked; `tools/testball.py` with 2 and 3 points: 0 differences) |
| 5b | 2 against 2: the pass (a short SPACE), you control the player with the ball or the one nearest to it; the computer's teammates | full games in the emulator | **done** (`build/step5b.png`; 2- and 4-minute games to the end; passes both ways; 30 frames/s in both modes) |
| 6 | Sounds, one at a time (bounce, rim, basket, whistle, crowd) | WAVs to choose from | **done** 30/12: bounce (step 3); rim done (the metallic clang, owner's choice 30/12); basket done (the long swish, owner's choice 30/12); whistle done (the referee's trill, owner's choice 30/12); end buzzer done (the long low buzz, owner's choice 30/12); no crowd (the owner tried 3 and preferred the game without it) |
| 7 | Title screen, music, tape `.ct2`, disk `.dsk`, instructions | load and play in the emulator | **done** 31/12 (final tape check: title at 83 s with the tune, menu, a 2-minute 1 against 1 to the end with the buzzer, back to the menu, which kept the choice, a 2-minute 2 against 2 to the end, back to the menu): title screen done (`build/title.png`, owner liked it 30/12); title tune done (`build/music.wav`, owner liked it); no packing of the program (the owner finds the 82 s tape fine, 31/12); disk `build/garrafao.dsk` (`make disk`, CALL 49408, the title in 4 s; a whole 2-minute game checked from it); instructions updated |

## 3. The owner's decisions (29/12/2026)

- **Court:** layout A, the whole court from the side, a night street court.
- **Menu:**
  - 1 against 1, or 2 against 2.
  - 2 or 4 minutes.
- **Opponent:** only against the computer.
- **Keys:** only the arrows and SPACE.
- **2 against 2:** the player with the ball chooses between passing to the teammate and shooting.

### Decisions taken by the assistant (to confirm)

- **SPACE in 2 against 2:**
  - A short press (released within about 1/4 s) passes.
  - Holding it jumps, and releasing it shoots, as in a jump shot.
  - In 1 against 1, SPACE always shoots.
- **Who you control in 2 against 2:**
  - In attack, the player with the ball.
  - In defence, the teammate nearest the ball.
  - The computer moves the other one.
- **SPACE and who you control:** confirmed by the owner on 30/12/2026.
- **Scoreboard:**
  - White digits drawn in whole pixel pairs, so they show no colour fringes.
  - A cyan bar under the home score (you), a red bar under the visitors (the computer).

## 4. How the program works

- **Memory:**
  - Code and data from `$4000` to `$9FFF`.
  - Two hi-res pages, `$2000` and `$A000`. One is shown while the other is drawn, so nothing
    flickers.
  - A clean copy of the court at `$D000` (the RAM under the ROM), used to erase the players.
- **The players** (`tools/mksprites.py`, `src/shift.s`, `src/players.s`):
  - Our own figures, 7 pixel pairs wide and 24 lines tall. Each has a mask, so it covers the white
    lines.
  - Facing right: standing, plus 4 running poses. The left-facing ones are mirrors.
  - The program carries each figure once (mask, white, team colour: 1.7 KB). At the start the
    6502 makes the 7 shifts of each one (one for each pixel a pair can start at in a byte) for
    both teams, cyan and red: 24 KB in the free RAM (after the program, `$0800-$1FFF` and
    `$F000-`), about 2 s. Drawing is then just AND/OR. `tools/testshift.py` checks the 168
    blocks against the Python version: 0 wrong.
  - Every player is moved by the same code from a keys byte: yours come from the keyboard, the
    computer's from `src/cpu.s`. So both follow the same rules.
- **The frame:** read the keys, move, erase the old figure from the clean court, draw the new one,
  show the page. A fixed wait keeps about 28 frames a second; it will shrink as the work grows.
- **Moving:** 1 1/3 pairs sideways and two lines in depth each frame (the owner found the first
  speeds too slow, 30/12/2026), so the 8 directions come from combining the arrows.
- **The ball** (`src/ball.s`, model `tools/ballmodel.py`, check `tools/testball.py`):
  - Held: dribbled at the front hand (a bounce every 16 frames), or over the head in a jump.
  - SPACE jumps; with the ball, letting SPACE go shoots (or the landing does). The best moment
    is the top of the jump: the error grows with the distance from it and with the distance to
    the hoop.
  - The flight is fixed-point physics (x, depth, height; gravity 1/4 line per frame²), aimed to
    reach the rim in 22 + distance/8 frames. There: in (2 points), the rim (it jumps up and
    away, and can still fall in), or a miss. The board sends it back. It bounces on the floor,
    slows down and rolls; the player catches it by touching it.
  - The bounce sound: a short knock of our own (random speaker clicks that thin out), played in
    the frame's wait, so the speed does not change. Owner asked for it on 30/12/2026.
- **The computer** (`src/cpu.s`):
  - With the ball: dribbles to a spot chosen at random in front of its hoop, going around you in
    depth, jumps and lets go near the top of the jump; after about 5 s it shoots anyway.
  - Defending: stays between you and its hoop, close enough to steal; may jump at your shot (a
    block: a jumping player of the other team catches a shot that passes its hands).
  - A free ball: it runs to it; a shot on its way: it waits under the hoop for the rebound.
  - **Level 1-3:** how often it hesitates, how well it times the release, how often it steals
    and blocks.
- **Steals:** touching the player who dribbles, with the ball low, may take it (a chance per
  frame); then 1 s with no steal.
- **After a basket:** a pause of 1.5 s, then the other team restarts with the ball near the
  centre, on its own half; the defender in front of it.
- **The tape** loads in about 82 s up to the title (the menu, texts, 2 against 2, sounds and title
  made it grow from 50 s); the owner finds that fine, so the program is not packed.
- **The menu** (`tools/mktext.py`, our own letters in `tools/font.py`): up/down choose the row,
  left/right the option, SPACE plays. The screen is a packed picture; the program draws only
  the marks (a red block before the active row, a cyan bar under each choice).
- **The clocks:** a second every 30 frames (the game runs at about 30.5 frames a second).
  - The game clock counts down from 2:00 or 4:00. It does not stop after a basket.
  - The shot clock: 15 s, shown over the board of the hoop being attacked. It runs only while
    a player holds the ball on the floor. It starts again when the other team gets the ball or
    when the ball touched the rim; not after a pass (2 against 2). At 0 the ball goes to the
    other team, as after a basket, with no points.
- **3 points:** the line is a half ellipse around each rim's floor point (30 pairs along the
  court, 64 lines in depth), drawn on the court by `tools/mkcourt.py`, which also writes the
  same shape for the program (`build/three.inc`). A shot counts 3 when the shooter's feet are
  beyond it.
- **The end:** at 0:00 a shot on its way still counts, and so does a ball off the rim or the
  board that can still fall in. Then a box over the court says who won (or a draw); SPACE goes
  back to the menu, which keeps the last choices.
- **2 against 2** (step 5b):
  - Players 0 and 2 are home, 1 and 3 the visitors; they start in two pairs, one nearer to us.
  - SPACE with the ball: let go within 7 frames (about 1/4 s) it is a pass; held longer the
    player jumps, and letting go shoots.
  - The pass flies in an arc to the teammate's hands in 8 + distance/4 frames. For its first
    10 frames only the receiver can catch it; after that anyone who touches it does, so a long
    pass can be intercepted.
  - You control the home player with the ball; otherwise the one nearest to the ball (the other
    must be nearer by 8 to take over, so control does not jump back and forth). A small white
    arrow over the head shows which one.
  - The computer moves everyone else. Without the ball, a teammate of the holder waits free on
    the other side, in front of the hoop. A defender marks its man (0 and 1, 2 and 3): close to
    the holder, 10 pairs away from a man without the ball. With the ball loose, the nearer of
    each team runs to it and the other marks its man; on a pass, the receiver runs to it. The
    computer's holder may pass after 1 s (one time in two).
  - To keep 30 frames a second with 4 players, the players are drawn and erased by faster
    routines made for their 3-byte width (`DrawObj3`, `Erase3`), and the frame's wait is
    shorter in 2 against 2.
- **Sound effects** (step 6, `tools/mksounds.py`): a tone player inside the frame's wait.
  Each effect is a list of chunks of about 1.3 ms; in each the speaker makes a few periods of a
  pulse whose width falls, so the sound dies away. An effect has priority over the bounce.
  With 2 against 2 the wait is shorter (5 chunks), so a long effect is spread over 2 frames.
  - The rim: a metallic clang (1.9 and 2.75 kHz alternating, 13 ms), chosen by the owner on
    30/12/2026 among 3 variants.
  - The basket (the ball through the net): variant 0 a long swish, a hiss of random high tones
    (2.5-6.5 kHz) that swells and dies (36 chunks, 3 frames); 1 a short, higher swish (18
    chunks); 2 a "plim", two notes going up (1.3 then 2 kHz, 20 chunks).
    The owner chose the long swish (variant 0) on 30/12/2026.
  - The whistle (the shot clock runs out): played at once by `Blow`, a square wave from a
    list of segments, while the game waits (play stops at a whistle anyway); it comes after
    the frame that shows 00. Variant 0 a referee's trill (3.0 and 2.6 kHz alternating every
    12 ms, 400 ms); 1 two short trilled blasts (150 ms each, 80 ms apart); 2 one steady blast
    (2.8 kHz, 350 ms). The owner chose the trill (variant 0) on 30/12/2026.
  - The end buzzer: played at once by `Buzz` when the result appears (it is also the pause
    before SPACE counts): a pulse with long loops (20 cycles), so it can go low. Variant 0 a
    long low buzz (220 Hz, narrow pulse, 1.2 s); 1 a two-tone horn (247 and 330 Hz
    alternating every 25 ms, 1 s); 2 three short beeps and a long one (440 Hz, then 880 Hz,
    1.3 s). The owner chose the long low buzz (variant 0) on 30/12/2026.
  - No crowd: 3 kinds were tried (a roar, a cheer with claps, a short "ooh") and the owner
    preferred the game without one (30/12/2026).
- **The title screen** (step 7, `tools/mktitle.py`, our own art): the name in big letters, a
  cyan player jumping to shoot over a red defender, the ball's arc to the hoop, and on the
  floor the old bottle-shaped lane, painted red, that gives the game its name. It is shown
  once, right after loading, while the figures are shifted (about 2 s); SPACE goes to the
  menu. Its packed picture (1.4 KB) lies where the shifts go, so it costs no memory, only tape
  time (about 6 s more; the owner finds the whole load, about 82 s, fine, so the program is not
  packed).
- **The title tune** (`tools/mksounds.py`, our own, in G major, 4 bars and a rest, about 7.5 s,
  over and over): plays on the title screen once the figures are shifted, until SPACE. A note
  is a square wave (the buzzer's pulse routine, 20-cycle loops); SPACE is read every 1/16th.
- **For the player:** `dist/` holds the tape (`garrafao.ct2`), the disk (`garrafao.dsk`) and the
  instructions (`INSTRUCOES.txt`, in Portuguese); `make` refreshes the tape and the disk there.
- **The computer's level** is the menu's third row (31/12/2026, at the owner's request: easy,
  medium, hard; medium the first time); it no longer follows the score. It sets the computer's
  hesitation, shot timing, steals and blocks, and your own chance to steal (40, 24 or 12 /256
  per frame). Your touch for a steal is wider than the computer's (6 pairs and 6 lines against
  4) and the ball may be higher in the dribble (under 9 against 5): with the two figures on top
  of each other for 1 s, in the emulator you stole 13, 10 and 5 times out of 15.
- **The "little squares" were the disk interface** (31/12/2026, found from the owner's
  screenshot): some figure shifts lived at `$C100-$C1FF`, under the ROM, but with the disk
  interface plugged that page always reads the interface's boot ROM, even with the RAM
  selected; those shifts were drawn as garbage (green and blue blocks) when the game ran from
  the disk. The figures now start at `$C200` there (`src/shift.s`); a fuzz of random keys,
  every frame checked for green or blue in the court, found them in 3 of 3 runs before and in
  none of 8 runs after (disk and tape, 1 and 2 against 2).
- **Overlapping players** (31/12/2026, after the owner saw "little squares" on their player
  when the computer came close): each figure's inner gaps (between the arms and the body,
  between the legs) are now black in its mask, so the figure in front hides the one behind
  completely inside its outline instead of making a mosaic of the two; and your player counts
  8 lines nearer when the depths are compared, so that at about the same depth it stays whole,
  on top, instead of the two swapping every frame.

### Decisions taken by the assistant in step 4 (confirmed by the owner on 30/12/2026)

- **The computer's level was automatic** (2 when the score is close, 3 when you lead by 6 or
  more, 1 when it leads by 6 or more); on 31/12/2026 the owner asked for 3 levels to choose,
  and the menu's choice replaced it.
- **You attack the right hoop**; the computer attacks the left one.
- **After a basket the players are put back** near the centre (no inbound pass from the line).

### Decisions taken by the assistant in step 5a (confirmed by the owner on 30/12/2026)

- **Shot clock of 15 s** (games are short), shown over the board of the hoop being attacked,
  as on real courts. Confirmed by the owner on 30/12/2026.
- **A tied game ends as a draw** ("EMPATE!"), with no overtime. Confirmed by the owner on
  30/12/2026.

### Decisions taken by the assistant in step 5b (confirmed by the owner on 30/12/2026)

- **A pass can be intercepted** only after its first 10 frames (so only long passes).
- **The computer passes** at most once per possession, after 1 s, one time in two.
- **The mark over your player** is a small white arrow.

## 5. Choices that were offered (for the record)

**Layout and colours** (`build/layouts.png`; tools: `tools/mockup.py`, `tools/tkimg.py`, which
apply the TK2000's real colour rules):

| Option | What it is | Cost / risk |
|---|---|---|
| **A** | The whole court from the side; a night street court (black floor, white lines); teams cyan and red | No colour clash (the floor is black). Small players, as in the genre's classics. |
| **B** (recommended) | Half court seen from behind the 3-point line; the hoop at the top centre; green floor; teams blue and black | Cheapest to draw: the background never moves, only the players are redrawn. The perspective gives depth. Fits the name, a one-on-one at one basket. |
| **C** | The court from the side with players twice as big; the picture follows the ball (two screens wide); blue floor; teams white and black | The most detail, but scrolling costs fps on the TK2000. |

**Also to choose:**

- **Players per team:** 1 against 1, or 2 against 2.
- **Game length:** 2, 4 or 8 minutes.
- **Keys:**
  - Proposed for player 1: arrows, SPACE = shoot.
  - Proposed for player 2: W A S D, TAB = shoot (to be checked on the TK2000 keyboard).
- **Every sound, and the title screen.**

## Tools

| File | What |
|---|---|
| `tools/vcs.py` | Atari 2600 simulator (py65), for the study |
| `tools/dis2600.py`, `tools/coverage.py` | the disassembly of the studied cartridge |
| `tools/shots.py` | screenshots of the studied cartridge |
| `tools/testshift.py` | the 6502's figure shifts checked against Python (py65) |
| `tools/ballmodel.py`, `tools/testball.py` | the ball in Python, and the 6502 version checked against it (py65) |
| `tools/mksprites.py` | the player figures, pre-shifted, and `build/sprites.png` |
| `tools/font.py`, `tools/mktext.py` | our own letters; the menu screen and the end-of-game boxes (`build/menu.png`) |
| `tools/mktitle.py` | the title screen (`build/title.png`) |
| `tools/mksounds.py` | the sound effects' tables (variants to choose from) |
| `tools/mkcourt.py` | the court, packed, and the 3-point line's shape (`build/three.inc`) |
| `tools/tkimg.py`, `tools/mockup.py` | TK2000 mock-ups with the real colour rules |
| `tools/harness/`, `tools/mkct2.py`, `tools/mkdsk.py`... | the headless emulator and the tape/disk tools (from the tk2000-port skill) |
