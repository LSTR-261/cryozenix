{ pkgs, ... }:
{
  # Custom 7x7 Nonogramm Adventskalender Service (Port 8099)
  systemd.services.advent-calendar = {
    description = "Custom 7x7 Nonogram Advent Calendar";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];

    serviceConfig = {
      DynamicUser = true;
      Restart = "on-failure";
      ReadOnlyPaths = [ "/srv/data/advent" ];
      ExecStart =
        let
          adventScript = pkgs.writeText "advent.py" ''
            import json, os, html
            from datetime import date
            from http.server import BaseHTTPRequestHandler, HTTPServer
            from urllib.parse import urlparse, parse_qs

            DATA_DIR = "/srv/data/advent"
            PHOTOS_DIR = os.path.join(DATA_DIR, "photos")
            CONFIG_FILE = os.path.join(DATA_DIR, "days.json")
            PREVIEW_SECRET = "test123"

            # Alle 128 möglichen 7-Bit-Zeilen nach ihren Nonogramm-Hinweisen gruppieren
            def get_clues(bits):
                clues, run = [], 0
                for b in bits:
                    if b:
                        run += 1
                    elif run:
                        clues.append(run)
                        run = 0
                if run:
                    clues.append(run)
                return tuple(clues) if clues else (0,)

            MASKS_BY_CLUE = {}
            for _m in range(128):
                _bits = [(_m >> (6 - _i)) & 1 for _i in range(7)]
                MASKS_BY_CLUE.setdefault(get_clues(_bits), []).append(_m)

            def parse_grid(raw_grid):
                rows = [r.strip() for r in raw_grid]
                if len(rows) != 7 or any(len(r) != 7 for r in rows):
                    return None
                return [[1 if ch == "1" else 0 for ch in r] for r in rows]

            def grid_clues(grid):
                row_clues = [list(get_clues(row)) for row in grid]
                col_clues = [list(get_clues([grid[r][c] for r in range(7)])) for c in range(7)]
                return row_clues, col_clues

            # Exakter 7x7-Backtracking-Solver: bricht ab, sobald >= 2 Lösungen gefunden sind
            def count_solutions(row_clues, col_clues):
                row_cands = [MASKS_BY_CLUE.get(tuple(rc), []) for rc in row_clues]
                col_cands = [MASKS_BY_CLUE.get(tuple(cc), []) for cc in col_clues]
                if any(not rc for rc in row_cands) or any(not cc for cc in col_cands):
                    return 0

                found = 0
                def dfs(r, cur_cols):
                    nonlocal found
                    if found >= 2:
                        return
                    if r == 7:
                        found += 1
                        return
                    shift_r = 6 - r
                    for rm in row_cands[r]:
                        next_cols = []
                        ok = True
                        for c in range(7):
                            bit = (rm >> (6 - c)) & 1
                            filtered = [cm for cm in cur_cols[c] if ((cm >> shift_r) & 1) == bit]
                            if not filtered:
                                ok = False
                                break
                            next_cols.append(filtered)
                        if ok:
                            dfs(r + 1, next_cols)
                            if found >= 2:
                                return

                dfs(0, col_cands)
                return found

            def load_days():
                if not os.path.isfile(CONFIG_FILE):
                    return {}
                with open(CONFIG_FILE, "r", encoding="utf-8") as f:
                    return json.load(f)

            def is_day_unlocked(day_num, is_preview):
                if is_preview:
                    return True
                today = date.today()
                return today.month == 12 and today.day >= day_num

            INDEX_HTML = r"""<!DOCTYPE html>
            <html lang="de">
            <head>
              <meta charset="UTF-8">
              <meta name="viewport" content="width=device-width, initial-scale=1.0">
              <title>Adventskalender ✨</title>
              <style>
                :root {
                  --bg: #122620;
                  --card: #fdfbf7;
                  --gold: #d4af37;
                  --red: #9e2a2b;
                  --green: #2d6a4f;
                  --text: #2b2b2b;
                }
                * { box-sizing: border-box; margin: 0; padding: 0; }
                body {
                  min-height: 100vh;
                  background: radial-gradient(circle at top, #1d3c34 0%, var(--bg) 100%);
                  font-family: 'Georgia', serif;
                  color: var(--text);
                  display: flex;
                  align-items: center;
                  justify-content: center;
                  padding: 18px 12px;
                  overflow-x: hidden;
                }
                .snow { position: fixed; inset: 0; pointer-events: none; z-index: 0; }
                .card {
                  position: relative; z-index: 1;
                  background: var(--card);
                  max-width: 480px; width: 100%;
                  border-radius: 16px;
                  padding: 22px 16px 26px;
                  box-shadow: 0 20px 50px rgba(0,0,0,0.45);
                  border: 2px solid var(--gold);
                  text-align: center;
                  animation: fadeIn 0.4s ease-out;
                }
                .badge {
                  display: inline-block;
                  background: var(--red); color: #fff;
                  padding: 6px 16px; border-radius: 999px;
                  font-size: 0.9rem; letter-spacing: 1px;
                  margin-bottom: 14px; text-transform: uppercase;
                }
                .preview-banner {
                  background: #fff3cd; color: #856404;
                  border: 1px solid #ffeeba; border-radius: 8px;
                  padding: 6px 10px; font-size: 0.85rem; margin-bottom: 14px;
                  font-family: sans-serif;
                }
                .hint { color: #555; margin-bottom: 16px; font-size: 0.95rem; line-height: 1.4; }

                /* Kalender-Übersicht */
                .doors {
                  display: grid;
                  grid-template-columns: repeat(4, 1fr);
                  gap: 10px;
                  margin-top: 6px;
                }
                .door {
                  aspect-ratio: 1;
                  border-radius: 12px;
                  border: 2px solid var(--gold);
                  background: var(--red);
                  color: #fff;
                  font-family: 'Georgia', serif;
                  font-size: 1.3rem;
                  font-weight: bold;
                  cursor: pointer;
                  display: flex;
                  flex-direction: column;
                  align-items: center;
                  justify-content: center;
                  position: relative;
                  transition: transform 0.12s, box-shadow 0.15s;
                  box-shadow: 0 4px 10px rgba(0,0,0,0.18);
                }
                .door:hover:not(:disabled) { transform: translateY(-2px); box-shadow: 0 6px 14px rgba(0,0,0,0.25); }
                .door.solved { background: var(--green); border-color: var(--gold); }
                .door.locked {
                  background: #e5e0d5;
                  border-color: #ccc5b9;
                  color: #8a817c;
                  cursor: not-allowed;
                  box-shadow: none;
                }
                .door .sub { font-size: 0.72rem; margin-top: 2px; font-weight: normal; }

                /* 7x7 Nonogramm */
                .nono-wrap {
                  display: inline-grid;
                  grid-template-columns: auto repeat(7, 36px);
                  gap: 3px;
                  margin: 4px auto 16px;
                  user-select: none;
                  -webkit-user-select: none;
                  font-family: sans-serif;
                }
                @media (max-width: 390px) {
                  .nono-wrap { grid-template-columns: auto repeat(7, 31px); gap: 2px; }
                }
                .clue-col {
                  display: flex;
                  flex-direction: column;
                  justify-content: flex-end;
                  align-items: center;
                  padding-bottom: 4px;
                  font-size: 0.82rem;
                  font-weight: bold;
                  color: #2b2b2b;
                  line-height: 1.15;
                }
                .clue-row {
                  display: flex;
                  justify-content: flex-end;
                  align-items: center;
                  gap: 5px;
                  padding-right: 6px;
                  font-size: 0.82rem;
                  font-weight: bold;
                  color: #2b2b2b;
                  white-space: nowrap;
                }
                .clue-done { color: #a8a29e; text-decoration: line-through; }
                .ncell {
                  aspect-ratio: 1;
                  background: #fff;
                  border: 1.5px solid #444;
                  border-radius: 5px;
                  cursor: pointer;
                  display: flex;
                  align-items: center;
                  justify-content: center;
                  font-size: 1.05rem;
                  font-weight: bold;
                  color: var(--red);
                  transition: background 0.1s, transform 0.08s;
                  -webkit-tap-highlight-color: transparent;
                }
                .ncell:active { transform: scale(0.92); }
                .ncell.fill { background: #1e3a34; border-color: #122620; }
                .ncell.cross { background: #f4efe6; color: #9e2a2b; }

                .controls {
                  display: flex;
                  justify-content: center;
                  gap: 8px;
                  flex-wrap: wrap;
                  margin-bottom: 14px;
                }
                .mode-btn {
                  padding: 8px 14px;
                  border-radius: 999px;
                  border: 2px solid #ccc;
                  background: #fff;
                  font-family: sans-serif;
                  font-size: 0.9rem;
                  cursor: pointer;
                  color: #333;
                }
                .mode-btn.active {
                  border-color: var(--red);
                  background: var(--red);
                  color: #fff;
                }
                .btn {
                  background: transparent;
                  border: 1px solid #bbb;
                  color: #555;
                  padding: 8px 14px;
                  border-radius: 999px;
                  font-family: inherit;
                  font-size: 0.88rem;
                  cursor: pointer;
                }
                .btn:hover { border-color: var(--red); color: var(--red); }
                .status { min-height: 1.3em; font-size: 0.92rem; color: var(--red); margin-bottom: 10px; }

                /* Foto-Ansicht */
                .polaroid {
                  background: #fff; padding: 10px 10px 18px;
                  box-shadow: 0 6px 20px rgba(0,0,0,0.12);
                  border-radius: 4px; margin-bottom: 18px;
                }
                .polaroid img {
                  width: 100%; max-height: 58vh; object-fit: cover;
                  border-radius: 2px; display: block;
                }
                .caption { margin-top: 12px; font-style: italic; color: #555; font-size: 1.05rem; }
                .message { font-size: 1.05rem; line-height: 1.65; white-space: pre-line; margin-bottom: 20px; }
                .hidden { display: none; }
                @keyframes fadeIn { from { opacity: 0; transform: translateY(10px); } to { opacity: 1; transform: translateY(0); } }
              </style>
            </head>
            <body>
              <canvas class="snow" id="snow"></canvas>
              <main class="card">
                <div id="previewBanner" class="preview-banner hidden">🛠️ Testmodus aktiv (Datumssperre aus)</div>

                <!-- 1. Kalender-Übersicht -->
                <div id="calendarView">
                  <div class="badge">🎄 Adventskalender 🎄</div>
                  <p class="hint">Wähle ein Türchen und löse meine Nonogramme, um unsere Überraschungen aufzudecken :)</p>
                  <div class="doors" id="doors"></div>
                </div>

                <!-- 2. Nonogramm-Ansicht -->
                <div id="puzzleView" class="hidden">
                  <div class="badge" id="puzzleBadge"></div>
                  <div class="controls">
                    <button class="mode-btn active" id="modeFill" onclick="setMode(1)">⬛ Ausmalen</button>
                    <button class="mode-btn" id="modeCross" onclick="setMode(2)">❌ Streichen</button>
                  </div>
                  <div id="nonoWrap" class="nono-wrap"></div>
                  <div class="status" id="puzzleStatus"></div>
                  <div class="controls">
                    <button class="btn" onclick="resetBoard()">Neu starten</button>
                    <button class="btn hidden" id="skipBtn" onclick="previewSolve()">⚡ Direkt zeigen</button>
                    <button class="btn" onclick="showCalendar()">← Übersicht</button>
                  </div>
                </div>

                <!-- 3. Foto-Ansicht -->
                <div id="dayView" class="hidden">
                  <div class="badge" id="dayBadge"></div>
                  <div class="polaroid">
                    <img id="dayPhoto" src="" alt="">
                    <div class="caption" id="dayCaption"></div>
                  </div>
                  <p class="message" id="dayMessage"></p>
                  <div class="controls">
                    <button class="btn" onclick="replayCurrent()">🧩 Nochmal rätseln</button>
                    <button class="btn" onclick="showCalendar()">← Alle Türchen</button>
                  </div>
                </div>
              </main>

              <script>
                const params = new URLSearchParams(location.search);
                const preview = params.get("preview") || "";
                const directDay = params.get("day") || "";
                const directReveal = params.get("reveal") === "1";
                if (preview) {
                  document.getElementById("previewBanner").classList.remove("hidden");
                  document.getElementById("skipBtn").classList.remove("hidden");
                }

                let daysData = [];
                let currentDay = null;
                let board = [];
                let toolMode = 1; // 1 = fill, 2 = cross

                function getSolvedMap() {
                  try { return JSON.parse(localStorage.getItem("advent_solved_v1") || "{}"); }
                  catch (e) { return {}; }
                }
                function saveSolved(dayNum, data) {
                  const m = getSolvedMap();
                  m[String(dayNum)] = data;
                  localStorage.setItem("advent_solved_v1", JSON.stringify(m));
                }

                function setMode(m) {
                  toolMode = m;
                  document.getElementById("modeFill").classList.toggle("active", m === 1);
                  document.getElementById("modeCross").classList.toggle("active", m === 2);
                }

                function showView(id) {
                  ["calendarView", "puzzleView", "dayView"].forEach(function(v) {
                    document.getElementById(v).classList.toggle("hidden", v !== id);
                  });
                }

                function showCalendar() {
                  renderCalendar();
                  showView("calendarView");
                }

                function renderCalendar() {
                  const wrap = document.getElementById("doors");
                  wrap.innerHTML = "";
                  const solved = getSolvedMap();

                  for (let d = 1; d <= 24; d++) {
                    const info = daysData.find(function(x) { return x.day === d; });
                    const btn = document.createElement("button");
                    btn.className = "door";
                    const isSolved = !!solved[String(d)];

                    if (!info || !info.unlocked) {
                      btn.classList.add("locked");
                      btn.disabled = true;
                      btn.innerHTML = "<span>" + d + "</span><span class='sub'>🔒</span>";
                    } else {
                      if (isSolved) btn.classList.add("solved");
                      btn.innerHTML = "<span>" + d + "</span><span class='sub'>" + (isSolved ? "✨" : "🧩") + "</span>";
                      btn.onclick = (function(item, alreadySolved) {
                        return function() {
                          currentDay = item;
                          if (alreadySolved) {
                            showDay(solved[String(item.day)]);
                          } else {
                            openPuzzle(item);
                          }
                        };
                      })(info, isSolved);
                    }
                    wrap.appendChild(btn);
                  }
                }

                function computeClues(arr) {
                  const res = [];
                  let run = 0;
                  for (let i = 0; i < arr.length; i++) {
                    if (arr[i] === 1) { run++; }
                    else if (run > 0) { res.push(run); run = 0; }
                  }
                  if (run > 0) res.push(run);
                  return res.length ? res : [0];
                }

                function cluesEqual(a, b) {
                  if (a.length !== b.length) return false;
                  for (let i = 0; i < a.length; i++) if (a[i] !== b[i]) return false;
                  return true;
                }

                function openPuzzle(item) {
                  currentDay = item;
                  board = [];
                  for (let r = 0; r < 7; r++) board.push([0,0,0,0,0,0,0]);
                  document.getElementById("puzzleBadge").textContent = "🧩 " + item.day + ". Dezember";
                  document.getElementById("puzzleStatus").textContent = "";
                  renderBoard();
                  showView("puzzleView");
                }

                function resetBoard() {
                  if (!currentDay) return;
                  openPuzzle(currentDay);
                }

                function replayCurrent() {
                  if (currentDay) openPuzzle(currentDay);
                }

                function renderBoard() {
                  const wrap = document.getElementById("nonoWrap");
                  wrap.innerHTML = "";

                  // Ecke oben links
                  wrap.appendChild(document.createElement("div"));

                  // Spalten-Hinweise
                  for (let c = 0; c < 7; c++) {
                    const colArr = [];
                    for (let r = 0; r < 7; r++) colArr.push(board[r][c] === 1 ? 1 : 0);
                    const done = cluesEqual(computeClues(colArr), currentDay.col_clues[c]);
                    const div = document.createElement("div");
                    div.className = "clue-col" + (done ? " clue-done" : "");
                    div.innerHTML = currentDay.col_clues[c].join("<br>");
                    wrap.appendChild(div);
                  }

                  // Zeilen + Zellen
                  for (let r = 0; r < 7; r++) {
                    const rowArr = board[r].map(function(v) { return v === 1 ? 1 : 0; });
                    const done = cluesEqual(computeClues(rowArr), currentDay.row_clues[r]);
                    const rDiv = document.createElement("div");
                    rDiv.className = "clue-row" + (done ? " clue-done" : "");
                    rDiv.textContent = currentDay.row_clues[r].join(" ");
                    wrap.appendChild(rDiv);

                    for (let c = 0; c < 7; c++) {
                      const cell = document.createElement("button");
                      cell.type = "button";
                      cell.className = "ncell";
                      if (board[r][c] === 1) cell.classList.add("fill");
                      if (board[r][c] === 2) { cell.classList.add("cross"); cell.textContent = "×"; }

                      cell.onclick = (function(rr, cc) {
                        return function() {
                          board[rr][cc] = (board[rr][cc] === toolMode) ? 0 : toolMode;
                          renderBoard();
                          checkIfSolved();
                        };
                      })(r, c);

                      cell.oncontextmenu = (function(rr, cc) {
                        return function(e) {
                          e.preventDefault();
                          board[rr][cc] = (board[rr][cc] === 2) ? 0 : 2;
                          renderBoard();
                          checkIfSolved();
                        };
                      })(r, c);

                      wrap.appendChild(cell);
                    }
                  }
                }

                async function checkIfSolved() {
                  // Erst lokal prüfen, ob alle Zeilen- & Spaltenhinweise erfüllt sind
                  for (let r = 0; r < 7; r++) {
                    const rowArr = board[r].map(function(v) { return v === 1 ? 1 : 0; });
                    if (!cluesEqual(computeClues(rowArr), currentDay.row_clues[r])) return;
                  }
                  for (let c = 0; c < 7; c++) {
                    const colArr = [];
                    for (let r = 0; r < 7; r++) colArr.push(board[r][c] === 1 ? 1 : 0);
                    if (!cluesEqual(computeClues(colArr), currentDay.col_clues[c])) return;
                  }

                  let flat = "";
                  for (let r = 0; r < 7; r++) {
                    for (let c = 0; c < 7; c++) flat += (board[r][c] === 1 ? "1" : "0");
                  }

                  const url = "/api/verify?day=" + currentDay.day + "&grid=" + flat + (preview ? "&preview=" + encodeURIComponent(preview) : "");
                  const res = await fetch(url);
                  const data = await res.json();
                  if (data.status === "ok") {
                    saveSolved(data.day, data);
                    showDay(data);
                  }
                }

                async function previewSolve() {
                  if (!preview || !currentDay) return;
                  const url = "/api/verify?day=" + currentDay.day + "&skip=1&preview=" + encodeURIComponent(preview);
                  const res = await fetch(url);
                  const data = await res.json();
                  if (data.status === "ok") showDay(data);
                }

                function showDay(data) {
                  document.getElementById("dayBadge").textContent = "✨ " + data.day + ". Dezember ✨";
                  document.getElementById("dayPhoto").src = "/photos/" + encodeURIComponent(data.photo);
                  document.getElementById("dayCaption").textContent = data.caption;
                  document.getElementById("dayMessage").textContent = data.message;
                  showView("dayView");
                }

                async function init() {
                  const url = "/api/days" + (preview ? "?preview=" + encodeURIComponent(preview) : "");
                  const res = await fetch(url);
                  daysData = await res.json();
                  renderCalendar();

                  if (preview && directDay) {
                    const item = daysData.find(function(x) { return String(x.day) === String(directDay); });
                    if (item) {
                      currentDay = item;
                      if (directReveal) { previewSolve(); }
                      else { openPuzzle(item); }
                    }
                  }
                }
                init();

                // Schneefall
                const c = document.getElementById('snow'), ctx = c.getContext('2d');
                let w, h, flakes = [];
                const resize = function() { w = c.width = innerWidth; h = c.height = innerHeight; };
                addEventListener('resize', resize); resize();
                for (let i = 0; i < 55; i++) flakes.push({ x: Math.random()*w, y: Math.random()*h, r: Math.random()*3+1, s: Math.random()* 1+0.4 });
                (function draw() {
                  ctx.clearRect(0,0,w,h); ctx.fillStyle = 'rgba(255,255,255,0.75)'; ctx.beginPath();
                  for (let i = 0; i < flakes.length; i++) {
                    const f = flakes[i];
                    ctx.moveTo(f.x, f.y); ctx.arc(f.x, f.y, f.r, 0, Math.PI*2);
                    f.y += f.s; f.x += Math.sin(f.y * 0.01) * 0.5;
                    if (f.y > h) { f.y = -5; f.x = Math.random()*w; }
                  }
                  ctx.fill(); requestAnimationFrame(draw);
                })();
              </script>
            </body>
            </html>"""

            class Handler(BaseHTTPRequestHandler):
                def _send(self, status, ctype, content):
                    self.send_response(status)
                    self.send_header("Content-Type", ctype)
                    self.end_headers()
                    self.wfile.write(content if isinstance(content, bytes) else content.encode("utf-8"))

                def do_GET(self):
                    parsed = urlparse(self.path)
                    path = parsed.path
                    query = parse_qs(parsed.query)
                    is_preview = query.get("preview", [""])[0] == PREVIEW_SECRET

                    if path == "/":
                        self._send(200, "text/html; charset=utf-8", INDEX_HTML)
                        return

                    if path.startswith("/photos/"):
                        filename = os.path.basename(path)
                        filepath = os.path.join(PHOTOS_DIR, filename)
                        if os.path.isfile(filepath):
                            ext = os.path.splitext(filename)[1].lower()
                            ctype = {".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".png": "image/png", ".webp": "image/webp"}.get(ext, "application/octet-stream")
                            with open(filepath, "rb") as f:
                                self._send(200, ctype, f.read())
                            return
                        self.send_error(404)
                        return

                    # Liste aller Tage + Nonogramm-Hinweise (ohne Lösung!)
                    if path == "/api/days":
                        days = load_days()
                        out = []
                        for d_str in sorted(days.keys(), key=lambda x: int(x)):
                            d_num = int(d_str)
                            unlocked = is_day_unlocked(d_num, is_preview)
                            item = {"day": d_num, "unlocked": unlocked}
                            if unlocked:
                                grid = parse_grid(days[d_str].get("grid", []))
                                if grid:
                                    rc, cc = grid_clues(grid)
                                    item["row_clues"] = rc
                                    item["col_clues"] = cc
                            out.append(item)
                        self._send(200, "application/json", json.dumps(out))
                        return

                    # Lösung prüfen & Foto/Nachricht freigeben
                    if path == "/api/verify":
                        days = load_days()
                        d_str = query.get("day", [""])[0]
                        if d_str not in days:
                            self._send(200, "application/json", json.dumps({"status": "not_found"}))
                            return
                        d_num = int(d_str)
                        if not is_day_unlocked(d_num, is_preview):
                            self._send(200, "application/json", json.dumps({"status": "locked"}))
                            return

                        entry = days[d_str]
                        skip = is_preview and query.get("skip", [""])[0] == "1"
                        if not skip:
                            grid = parse_grid(entry.get("grid", []))
                            expected = "".join(str(b) for row in grid for b in row) if grid else ""
                            submitted = query.get("grid", [""])[0]
                            if submitted != expected:
                                self._send(200, "application/json", json.dumps({"status": "wrong"}))
                                return

                        self._send(200, "application/json", json.dumps({
                            "status": "ok",
                            "day": d_num,
                            "photo": entry.get("photo", ""),
                            "caption": entry.get("caption", ""),
                            "message": entry.get("message", "")
                        }))
                        return

                    # Admin- & Eindeutigkeits-Check (/admin?preview=test123)
                    if path == "/admin" and is_preview:
                        days = load_days()
                        cards = []
                        for d_str in sorted(days.keys(), key=lambda x: int(x)):
                            grid = parse_grid(days[d_str].get("grid", []))
                            if not grid:
                                badge = '<span class="err">❌ Kein gültiges 7×7-Grid</span>'
                                cells = ""
                            else:
                                rc, cc = grid_clues(grid)
                                sols = count_solutions(rc, cc)
                                if sols == 1:
                                    badge = '<span class="ok">✅ Eindeutig (1 Lösung)</span>'
                                else:
                                    badge = f'<span class="err">⚠️ Mehrdeutig ({sols}+ Lösungen!)</span>'
                                cells = "".join(
                                    f'<div class="c {"on" if b else ""}"></div>'
                                    for row in grid for b in row
                                )
                            cards.append(f"""
                              <div class="card">
                                <div class="title">Tag {html.escape(d_str)}</div>
                                <div class="badge">{badge}</div>
                                <div class="grid">{cells}</div>
                                <div class="links">
                                  <a href="/?preview={PREVIEW_SECRET}&day={html.escape(d_str)}">🧩 Spielen</a>
                                  <a href="/?preview={PREVIEW_SECRET}&day={html.escape(d_str)}&reveal=1">🖼️ Foto</a>
                                </div>
                              </div>
                            """)
                        page = f"""<!DOCTYPE html><html lang="de"><head><meta charset="UTF-8"><title>Nonogramm Admin & Check</title>
                        <style>
                          body {{ font-family: sans-serif; padding: 20px; background: #f6f6f6; }}
                          .wrap {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(185px, 1fr)); gap: 16px; margin-top: 16px; }}
                          .card {{ background: #fff; border: 1px solid #ddd; border-radius: 10px; padding: 14px; text-align: center; }}
                          .title {{ font-weight: bold; font-size: 1.1rem; margin-bottom: 6px; }}
                          .badge {{ font-size: 0.82rem; margin-bottom: 10px; }}
                          .ok {{ color: #1b7a3d; font-weight: bold; }}
                          .err {{ color: #c1121f; font-weight: bold; }}
                          .grid {{ display: grid; grid-template-columns: repeat(7, 18px); gap: 2px; justify-content: center; margin-bottom: 10px; }}
                          .c {{ width: 18px; height: 18px; border: 1px solid #ccc; background: #fff; }}
                          .c.on {{ background: #1e3a34; border-color: #122620; }}
                          .links {{ display: flex; justify-content: center; gap: 12px; font-size: 0.85rem; }}
                          a {{ color: #0066cc; text-decoration: none; }}
                        </style></head><body>
                        <h2>🎄 Adventskalender 7×7 Nonogramm-Check</h2>
                        <p>Jedes Motiv wird live auf mathematische Eindeutigkeit geprüft. Änderungen an <code>days.json</code> sind nach Neuladen sofort aktiv.</p>
                        <div class="wrap">{"".join(cards)}</div></body></html>"""
                        self._send(200, "text/html; charset=utf-8", page)
                        return

                    self.send_error(404)

            if __name__ == "__main__":
                HTTPServer(("127.0.0.1", 8099), Handler).serve_forever()
          '';
        in
        "${pkgs.python3}/bin/python3 ${adventScript}";
    };
  };
}
