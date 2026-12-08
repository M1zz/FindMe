#!/bin/zsh
# 스토어 스크린샷 원본(아이폰 6.9") 캡처 — 한국어.
#
# 사용법: scripts/capture_screenshots.sh <시뮬레이터 UDID>
# 준비: Debug 빌드를 그 시뮬레이터에 설치해 둔다 (장면 인자 -ScreenshotScene 은 Debug 전용).
# 결과: docs/screenshots/raw/NN-….png → 그다음 scripts/make_marketing_screenshots.py
set -e
U=$1
APP=com.leeo.FindMe
ROOT=${0:A:h:h}
OUT=$ROOT/docs/screenshots/raw
mkdir -p $OUT
xcrun simctl boot $U 2>/dev/null || true
xcrun simctl bootstatus $U >/dev/null
xcrun simctl ui $U appearance light
xcrun simctl status_bar $U override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4

# 예시 데이터: 초인종 둘, 받은 띵똥 넷, 누른 초인종 둘. 날짜는 실행 시각에서 거꾸로 센다(목록이 "몇 분 전" 으로 보이게).
xcrun simctl terminate $U $APP 2>/dev/null || true
python3 - $U $APP <<'PY'
import json, subprocess, sys, time, uuid
U, APP = sys.argv[1], sys.argv[2]
now = time.time() - 978307200          # JSONDecoder 기본 날짜(2001 기준 초)
OID = "screenshot-owner"
def bell(name, memo): return {"name": name, "memo": memo, "ownerName": "김멘토", "ownerID": OID}
def uid(k): return str(uuid.uuid5(uuid.NAMESPACE_URL, "ringrong-" + k)).upper()
saved = [{"id": uid("b1"), "data": bell("연구실 302호", "자리에 없으면 눌러 주세요"), "createdAt": now - 86400 * 9, "updatedAt": now - 86400 * 9, "isFavorite": True},
         {"id": uid("b2"), "data": bell("상담실", "상담 중일 수 있어요"), "createdAt": now - 86400 * 3, "updatedAt": now - 86400 * 3, "isFavorite": False}]
rings = [{"id": uid("r1"), "locationName": "연구실 302호", "viewerName": "이서연", "viewedAt": now - 120, "recordName": "s1", "isRead": False},
         {"id": uid("r2"), "locationName": "상담실", "viewerName": "박지호", "viewedAt": now - 2400, "recordName": "s2", "isRead": True, "reply": "later30"},
         {"id": uid("r3"), "locationName": "연구실 302호", "viewerName": "택배", "viewedAt": now - 10800, "recordName": "s3", "isRead": True, "reply": "leave"},
         {"id": uid("r4"), "locationName": "연구실 302호", "viewerName": "최민준", "viewedAt": now - 90000, "recordName": "s4", "isRead": True, "reply": "coming"}]
visited = [{"id": uid("v1"), "data": {"name": "디자인 스튜디오", "memo": "", "ownerName": "한지수", "ownerID": "other-1"}, "lastRungAt": now - 5400, "ringCount": 3, "lastRingID": "v1", "lastReply": "coming"},
           {"id": uid("v2"), "data": {"name": "교수 연구실", "memo": "", "ownerName": "정교수", "ownerID": "other-2"}, "lastRungAt": now - 200000, "ringCount": 1, "lastRingID": "v2", "lastReply": "later30"}]
def put(key, value):
    subprocess.run(["xcrun", "simctl", "spawn", U, "defaults", "write", APP, key, "-data",
                    json.dumps(value, ensure_ascii=False).encode().hex()], check=True)
put("savedLocations", saved); put("viewNotifications", rings); put("visitedDoorbells", visited)
for k, v in (("ownerName", "김멘토"), ("ownerID", OID)):
    subprocess.run(["xcrun", "simctl", "spawn", U, "defaults", "write", APP, k, "-string", v], check=True)
subprocess.run(["xcrun", "simctl", "spawn", U, "defaults", "write", APP, "hasSeenOnboarding", "-bool", "YES"], check=True)
# Siri 안내 카드는 시뮬레이터 언어(영어)로 떠서 숨긴다
subprocess.run(["xcrun", "simctl", "spawn", U, "defaults", "write", APP, "siriTip.todayRings", "-bool", "NO"], check=True)
PY

wait_s() { until false; do sleep $1; break; done; }
failed=()
for scene in 01-qr:qr 02-inbox:inbox 03-ring:ring 04-visited:visited 05-bells:bells; do
  name=${scene%%:*}; arg=${scene##*:}
  xcrun simctl terminate $U $APP 2>/dev/null || true
  xcrun simctl launch $U $APP -AppleLanguages "(ko)" -AppleLocale ko_KR -ScreenshotScene $arg >/dev/null
  wait_s 6
  rm -f $OUT/$name.png
  xcrun simctl io $U screenshot --type=png $OUT/$name.png >/dev/null 2>&1 || failed+=($name)
done
xcrun simctl status_bar $U clear
if (( ${#failed} )); then echo "❌ 못 찍은 그림: $failed"; exit 1; fi
echo "✅ $OUT"
