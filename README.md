# WH3 General History Replay Viewer

- **Live Viewer / 웹 뷰어 바로 열기:** https://flyora1001.github.io/wh3-general-history/
- **Total War: WARHAMMER III Workshop item:** https://steamcommunity.com/sharedfiles/filedetails/?id=3859816749

An interactive campaign history and replay viewer for **Total War: WARHAMMER III** (`Immortal Empires` & `Realm of Chaos`).

**토탈 워: 워해머 3** 캠페인의 이동 경로, 전투 결과, 영토 판도 변화를 브라우저에서 한눈에 돌려보는 리플레이 뷰어입니다.

* **Live Viewer (GitHub Pages):** `https://flyora1001.github.io/wh3-general-history/`

* **Privacy:** Everything runs 100% locally in your browser. Your JSON save files are never uploaded to any server.

* **보안/개인정보:** 모든 JSON 파일은 사용자의 브라우저 안에서만 처리되며 외부 서버로 전송되지 않습니다.

## Features / 주요 기능

### English

* **Exact Territory Replay:** 1:1 region-masked maps for both **Immortal Empires** (`main_warhammer`) and **Realm of Chaos** (`wh3_main_chaos`). Captures, razes, settlement trades, and confederations stay synced even when faction/tag filters are enabled.

* **Multi-Army Clarity:** Unique color per army (`cqi`), line patterns by side (solid = player, long dash = allies/vassals, short dash = enemies/others), **Fade ON/OFF** toggle, hover spotlight, and a **multi-checkbox Army Filter**.

* **Battle Details:** Displays attacker/defender starting & remaining troop counts, casualties, loss percentages, and unit counts (when recorded by the mod).

* **Difficulty Badge:** Shows campaign difficulty (and battle difficulty when exposed by the game engine) in the top bar.

* **Faction Shields & Korean Support:** Scaled faction shield crests (supports loading your extracted `ui/flags` folder) plus built-in **KO / EN** toggle with official Korean faction (713) and region (948) names.

* **Tags & Notes:** Add tags (`★ Key`, `Decisive`, `Crisis`, `Counter`, `Expand`) and custom notes directly on any event, then export a `_tagged.json` file.

### 한국어

* **정밀 영토 판도 리플레이:** **불멸의 제국들**과 **혼돈의 영역**의 1:1 지역 마스크를 내장했습니다. 필터(`내 세력` / `동맹` / `태그`)를 켜더라도 점령·파괴·거래·합병으로 바뀌는 전체 판도는 항상 그대로 반영됩니다.

* **다중 군단 구분:** 군주(`cqi`)별 고유 색상, 진영별 선 패턴(실선 = 내 세력, 긴 점선 = 동맹/봉신, 짧은 점선 = 적/기타), **페이드 ON/OFF** 토글, 마우스 호버 강조, **체크박스 다중 군주 필터**를 제공합니다.

* **전투 병력 수치 표시:** 양쪽 진영의 투입 병력 수, 전투 후 병력 수, 피해율, 부대 수를 툴팁·하단 배너·우측 편집기에서 확인합니다.

* **난이도 배지:** 상단에 캠페인 난이도(및 엔진이 노출하는 경우 전투 난이도)가 표시됩니다.

* **세력 방패 및 한국어 완벽 지원:** 세력 문장(`ui/flags` 폴더 불러오기 지원)과 **한/영 전환**, 공식 한국어 세력명(713개)·지역명(948개)을 기본 내장했습니다.

* **태그 & 메모 저장:** 각 이벤트에 중요 태그와 자유 메모를 남기고 `_tagged.json`으로 내보낼 수 있습니다.

## How to Use / 사용 방법

1. Play your campaign with the mod enabled. Every time you save (manual save, `Ctrl+S` quick save, or end-of-turn autosave), the mod exports:

   * Latest file: `gh_history_export.json`

   * Archived file: `gh_YYMMDD_HHMMSS_<faction>_T<turn>.json`

   * Default path (Steam / Windows):

     ```
     C:\Program Files (x86)\Steam\steamapps\common\Total War WARHAMMER III\gh_history_export.json
     
     ```

2. Open the viewer (via GitHub Pages link or local `index.html`).

3. **Drag & drop** your `.json` file onto the browser window (or click **Load JSON**).

4. Optional:

   * Click **Flags Folder** and select your extracted `ui/flags` folder to display real WH3 faction crests.

   * Click **Sample Demo** to preview the viewer without a save file.

### Controls / 조작

* **Mouse wheel:** Zoom in / out

* **Left drag:** Pan the map

* **Hover marker / region:** View battle details, troop counts, and territory owner

* **Click marker / event list item:** Jump to that event and edit its tag & note

* **Sidebar tabs:** Switch between **Factions** (highlight/zoom to faction) and **Armies** (toggle multiple armies on/off)

* **In-game UI:** Zoom in/out buttons, pan buttons, **click-to-center** on the map, and quick tag popups on major events

## Project Structure / 파일 구조

```
wh3-general-history/
├─ index.html                     # Replay viewer (renamed from history_viewer.html)
├─ ie_regions_mask_embedded.js    # Immortal Empires region mask (file:// safe)
├─ roc_regions_mask_embedded.js   # Realm of Chaos region mask (file:// safe)
├─ maps/
│  ├─ ie_map.png
│  └─ roc_map.png
├─ README.md
└─ mod/                           # Optional mod script source
   ├─ script/campaign/mod/
   │  ├─ gh_general_history.lua
   │  ├─ gh_history_export.lua
   │  └─ gh_history_ui.lua
   └─ ui/gh_history/
      └─ gh_map_frame.twui.xml

```

## Notes / 참고사항

* **Zero-loss battles (0% casualties):** Starting/remaining counts cannot be reverse-calculated from `0%`, so the viewer falls back to loss percentage and casualties.

* **Modded factions/regions:** If a custom faction or region is not in the built-in Korean localization dictionary, it falls back cleanly to a readable English name.

* **Updates:** When updating the viewer, replace `index.html` and commit to your main branch — GitHub Pages updates automatically.

## License / 라이선스

This is a free, non-commercial fan-made project. Source code written by the author is licensed under the MIT License.  
Game assets—including map images (`maps/`), faction shield icons (`ui/flags/`), and localized game data—belong to **Creative Assembly** and **Games Workshop**, and are not covered by the MIT License. If the rights holders request removal of any game assets, they will be removed promptly.

본 프로젝트는 무료·비상업적 팬 프로젝트이며, 직접 작성한 소스 코드는 MIT 라이선스를 따릅니다.  
지도 이미지(`maps/`), 세력 방패 문장(`ui/flags/`), 로컬라이제이션 데이터 등 모든 게임 에셋의 권리는 **Creative Assembly** 및 **Games Workshop**에 있으며 MIT 라이선스 적용 대상이 아닙니다. 권리자 측의 삭제 요청이 있을 경우 해당 에셋은 즉시 제거됩니다.
