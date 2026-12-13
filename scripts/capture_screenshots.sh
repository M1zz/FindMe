#!/bin/zsh
# 스토어 스크린샷 원본(아이폰 6.9") 캡처 — 언어마다.
#
# 사용법: scripts/capture_screenshots.sh <시뮬레이터 UDID> [ko|en]   (기본 ko)
# 준비: Debug 빌드를 그 시뮬레이터에 설치해 둔다 (장면 인자 -ScreenshotScene 은 Debug 전용).
# 결과: docs/screenshots/raw/<언어>/NN-….png → 그다음 scripts/make_marketing_screenshots.py
set -e
U=$1
LANG_CODE=${2:-ko}
case $LANG_CODE in ko) LOCALE=ko_KR;; en) LOCALE=en_US;; *) echo "모르는 언어: $LANG_CODE"; exit 1;; esac
APP=com.leeo.FindMe
ROOT=${0:A:h:h}
OUT=$ROOT/docs/screenshots/raw/$LANG_CODE
mkdir -p $OUT
xcrun simctl boot $U 2>/dev/null || true
xcrun simctl bootstatus $U >/dev/null
xcrun simctl ui $U appearance light
xcrun simctl status_bar $U override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4

# 예시 데이터: 초인종 둘, 받은 띵똥 넷, 누른 초인종 둘. 날짜는 실행 시각에서 거꾸로 센다(목록이 "몇 분 전" 으로 보이게).
xcrun simctl terminate $U $APP 2>/dev/null || true
python3 - $U $APP $LANG_CODE <<'PY'
import json, subprocess, sys, time, uuid
U, APP, LANG = sys.argv[1], sys.argv[2], sys.argv[3]
# 앱은 자기 컨테이너의 설정 파일을 먼저 읽는다 → 거기에 쓴다 (전역 도메인에 쓰면 앱이 남긴 옛 값이 이긴다)
CONTAINER = subprocess.run(["xcrun", "simctl", "get_app_container", U, APP, "data"], capture_output=True, text=True, check=True).stdout.strip()
DOMAIN = CONTAINER + "/Library/Preferences/" + APP
# 예시 데이터의 글도 그 언어로 (사람 이름 · 장소 · 안내 글)
T = {
    "ko": dict(owner="김멘토", lab="연구실 302호", lab_memo="자리에 없으면 눌러 주세요", room="상담실", room_memo="상담 중일 수 있어요",
              v1="이서연", v2="박지호", v3="택배", v4="최민준", s1="디자인 스튜디오", o1="한지수", s2="교수 연구실", o2="정교수"),
    "en": dict(owner="Alex Kim", lab="Lab 302", lab_memo="If I'm not at my desk, ring me", room="Counseling Room", room_memo="I may be in a session",
              v1="Emma Lee", v2="Jake Park", v3="Delivery", v4="Ryan Choi", s1="Design Studio", o1="Mia Chen", s2="Professor's Office", o2="Dr. Jung"),
}[LANG]
now = time.time() - 978307200          # JSONDecoder 기본 날짜(2001 기준 초)
OID = "screenshot-owner"
def bell(name, memo): return {"name": name, "memo": memo, "ownerName": T["owner"], "ownerID": OID}
def uid(k): return str(uuid.uuid5(uuid.NAMESPACE_URL, "ringrong-" + k)).upper()
saved = [{"id": uid("b1"), "data": bell(T["lab"], T["lab_memo"]), "createdAt": now - 86400 * 9, "updatedAt": now - 86400 * 9, "isFavorite": True},
         {"id": uid("b2"), "data": bell(T["room"], T["room_memo"]), "createdAt": now - 86400 * 3, "updatedAt": now - 86400 * 3, "isFavorite": False}]
rings = [{"id": uid("r1"), "locationName": T["lab"], "viewerName": T["v1"], "viewedAt": now - 120, "recordName": "s1", "isRead": False},
         {"id": uid("r2"), "locationName": T["room"], "viewerName": T["v2"], "viewedAt": now - 2400, "recordName": "s2", "isRead": True, "reply": "later30"},
         {"id": uid("r3"), "locationName": T["lab"], "viewerName": T["v3"], "viewedAt": now - 10800, "recordName": "s3", "isRead": True, "reply": "leave"},
         {"id": uid("r4"), "locationName": T["lab"], "viewerName": T["v4"], "viewedAt": now - 90000, "recordName": "s4", "isRead": True, "reply": "coming"}]
visited = [{"id": uid("v1"), "data": {"name": T["s1"], "memo": "", "ownerName": T["o1"], "ownerID": "other-1"}, "lastRungAt": now - 5400, "ringCount": 3, "lastRingID": "v1", "lastReply": "coming"},
           {"id": uid("v2"), "data": {"name": T["s2"], "memo": "", "ownerName": T["o2"], "ownerID": "other-2"}, "lastRungAt": now - 200000, "ringCount": 1, "lastRingID": "v2", "lastReply": "later30"}]
def put(key, value):
    subprocess.run(["xcrun", "simctl", "spawn", U, "defaults", "write", DOMAIN, key, "-data",
                    json.dumps(value, ensure_ascii=False).encode().hex()], check=True)
put("savedLocations", saved); put("viewNotifications", rings); put("visitedDoorbells", visited)
for k, v in (("ownerName", T["owner"]), ("ownerID", OID)):
    subprocess.run(["xcrun", "simctl", "spawn", U, "defaults", "write", DOMAIN, k, "-string", v], check=True)
subprocess.run(["xcrun", "simctl", "spawn", U, "defaults", "write", DOMAIN, "hasSeenOnboarding", "-bool", "YES"], check=True)
# 누르기 화면의 이름 칸은 지난번에 적은 이름을 기억한다 → 비워서 위의 내 이름이 들어가게
subprocess.run(["xcrun", "simctl", "spawn", U, "defaults", "delete", DOMAIN, "viewerName"], capture_output=True)
# Siri 안내 카드는 화면을 가려서 숨긴다
subprocess.run(["xcrun", "simctl", "spawn", U, "defaults", "write", DOMAIN, "siriTip.todayRings", "-bool", "NO"], check=True)
PY

wait_s() { until false; do sleep $1; break; done; }
failed=()
for scene in 01-qr:qr 02-inbox:inbox 03-ring:ring 04-visited:visited 05-bells:bells; do
  name=${scene%%:*}; arg=${scene##*:}
  xcrun simctl terminate $U $APP 2>/dev/null || true
  xcrun simctl launch $U $APP -AppleLanguages "($LANG_CODE)" -AppleLocale $LOCALE -ScreenshotScene $arg >/dev/null
  wait_s 6
  rm -f $OUT/$name.png
  xcrun simctl io $U screenshot --type=png $OUT/$name.png >/dev/null 2>&1 || failed+=($name)
done
xcrun simctl status_bar $U clear
if (( ${#failed} )); then echo "❌ 못 찍은 그림: $failed"; exit 1; fi
echo "✅ $OUT"
