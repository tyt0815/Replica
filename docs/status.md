# 개발 상태

## Android 0.10.1 수정

- 홈·검색·설정·보관함의 탭 헤더를 본문 스크롤 영역에 넣었습니다. 검색 입력창도 검색 결과와 함께 스크롤됩니다. 보관함의 재생목록 추가 버튼은 오른쪽 위에 고정합니다.
- `./scripts/check-android.ps1`: 포맷, 정적 분석, 위젯 테스트 19개, 배포 서명과 Release APK `0.10.1+22` 검사 통과. 테스트에서 홈·검색·설정·보관함 헤더가 스크롤 후 사라지는 동작과 추가 버튼 위치·클릭을 확인했습니다.
- Android 15 x86_64 에뮬레이터에서 0.10.0 위에 설치했습니다. 360×360 화면에서 보관함 헤더를 스크롤한 뒤 추가 버튼으로 생성창이 열리는 것을 확인했습니다. 360×840에서 설정 헤더가 스크롤 후 사라지는 것을 확인했습니다.
- Fold8 네 가지 화면 상태는 기존 위젯 테스트로 확인했습니다. 해당 크기별 에뮬레이터 조작과 Fold8 실기기 회전·접기·펼치기는 이번 변경에서 미검증입니다.
- 내부 데이터 형식 변경은 없습니다. APK와 체크섬은 `dist/Replica-0.10.1-release.apk`와 해당 `.sha256`입니다. GitHub Release는 게시하지 않았습니다.

## 0.10.0 배포 결과

- [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.10.0)를 게시했습니다. 태그 커밋은 `ee3597ae1a0685f3c8e86024494ca7c1346f19b6`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.10.0.md`가 최종 검사, 빌드, 태그 푸시, 게시와 게시 전후 첨부물 다운로드 검증을 완료했습니다.
- 첨부물은 `Replica-0.10.0-release.apk`(27,113,371바이트)와 `Replica-0.10.0-release.apk.sha256`입니다. 내려받은 APK의 SHA-256은 `d12fe6cbbbce75582cb77a091ea99c72422ab528c24f55600ae80bd7d219bfa2`로 일치했습니다.
- Android 15 에뮬레이터에서 최종 Release APK 덮어쓰기 설치와 설정 → 업데이트 확인의 `현재 최신 버전(v0.10.0)을 사용 중입니다.` 표시를 확인했습니다.
- 이전 공개 버전에서의 앱 내 다운로드·취소·설치, Fold8·ARM64 실기기와 로그인 계정 제한 영상 검증은 남아 있습니다.

## Android 0.10.0 변경

- 미커밋 상태였던 네이티브 MSE 영상 재생 연결을 완료했습니다. 플레이어 초기화 전 로드 요청이 무시되는 문제와 기본 오디오 전용 설정을 수정했습니다.
- YMusic 4.0.27 공식 APK를 해시 검증하고 ARM64·x86_64 FFmpeg/MSE 라이브러리를 추출합니다. 서브모듈 포인터는 유지합니다.
- `./scripts/check-android.ps1`: 포맷, 정적 분석, 위젯 테스트 18개, 배포 서명 및 `0.10.0+21` APK 검사 통과.
- Android 15 x86_64 에뮬레이터에서 덮어쓰기 설치, 실제 검색 결과 선택, 영상 프레임과 48kHz 오디오 출력, 일시정지·재개, PiP 닫기 후 출력 중단을 확인했습니다.
- 에뮬레이터 360×840, 840×360, 710×840, 840×710 크기에서 영상 비율과 화면 전환을 확인했습니다. 전환 중 오디오 세션 121이 유지됐습니다. 실제 회전 센서·접기 동작과 Fold8·ARM64 실기기는 미검증입니다.
- 내부 데이터 형식 변경은 없습니다. 다음 시작점은 실기기 검증과 엔진 OTA 갱신·복구 확인입니다. [릴리스 노트](releases/0.10.0.md)

## Android 0.9.2 수정

- 홈 피드, 검색과 추천 영상 카드의 풀블리드 썸네일에 `12dp` 라운드 코너(`BorderRadius.circular(12)`)를 적용했다.
- `./scripts/check-android.ps1`에서 포맷, 정적 분석, Flutter 테스트 18개(라운드 코너 반경 검증 포함)와 서명된 Release APK `0.9.2+20`을 확인했다.
- Android 15 에뮬레이터(`emulator-5554`)에 Release APK를 설치하고 실제 검색 화면에서 풀블리드 썸네일의 12dp 라운드 코너를 확인했다. Fold8 실기기 확인은 남아 있다.

## 0.9.1 배포 결과

- [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.9.1)를 게시했다. 태그의 커밋은 `f72dc7e`이다. [릴리스 노트](releases/0.9.1.md)
- `Replica-0.9.1-release.apk`(24.7MB)와 `Replica-0.9.1-release.apk.sha256`을 첨부했다. 게시 전후 내려받은 APK의 SHA-256은 `50c60cccf13a6e8759e43bf4c4264bbc405f468842405c7829faf798fe7bfbaf`로 일치했다.
- Android 15 에뮬레이터(`emulator-5554`)의 `0.9.1+19`에서 설정 → **업데이트 확인**으로 `현재 최신 버전(v0.9.1)을 사용 중입니다.` 표시를 확인했다.
- 이전 버전에서의 인앱 업데이트 다운로드·취소·설치 흐름, 로그인 계정의 홈 피드, Fold8 실기기 확인은 남아 있다.

## Android 0.9.1 수정

- 홈 피드, 검색과 추천 영상 카드의 썸네일이 좌우 여백 없이 꽉 채워지도록 개편했다.
- `ReplicaBackend`가 영상 피드와 추천 영상에 `channel_url`과 캐시된 `channel_avatar`를 내려주고, UI가 채널 프로필 이미지를 원형으로 표시한다.
- 영상 카드 하단 정보의 구분자를 가운뎃점에서 공백으로 바꾸고, 조회수를 `▷90만` 형식의 삼각형 기호로 표시한다.
- 하단 탭 독에서 **홈** 탭을 **보관함** 왼쪽(`홈` · `보관함` · `검색`)으로 옮겼다.
- `./scripts/check-android.ps1`에서 포맷, 정적 분석, Flutter 테스트 18개와 서명된 Release APK `0.9.1+19`를 확인했다.
- Android 15 에뮬레이터(`emulator-5554`)에서 Release APK를 설치하고 실제 검색 결과의 풀블리드 썸네일, 채널 프로필 이미지, `▷조회수`와 공백 구분자, 하단 탭 순서를 확인했다. 로그인 계정의 홈 피드와 Fold8 실기기 확인은 남아 있다.

## 0.9.0 배포 결과

- [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.9.0)를 게시했다. 태그의 커밋은 `8e97ab3`이다. [릴리스 노트](releases/0.9.0.md)
- `Replica-0.9.0-release.apk`(24.7MB)와 `Replica-0.9.0-release.apk.sha256`을 첨부했다. 게시 전후 내려받은 APK의 SHA-256은 `0ff7572849f5f3696c7f2704055cc2b4fd5177ba1dbe4c17744fa243f964b6f9`로 일치했다.
- Android 15 에뮬레이터(`emulator-5554`)에 Release APK `0.9.0+18`을 설치하고 설정의 **업데이트 확인**에서 `현재 최신 버전(v0.9.0)을 사용 중입니다.` 표시를 확인했다.
- 이전 버전에서의 인앱 업데이트 다운로드·취소·설치 흐름, 로그인 계정의 홈 피드, Fold8 실기기 확인은 남아 있다.

## Android 0.9.0 변경

- 홈과 검색에 원본 비율을 유지하는 16:9 영상 카드를 적용했다. 재생시간, 채널, 조회수와 게시 경과 시간을 표시한다. 조회수는 `1023`, `1만`, `1.2만` 형식이다. 게시 경과 시간은 한 단위로 표시한다. 홈과 검색의 하단에서는 YMusic의 다음 페이지를 불러온다.
- 선택된 탭을 다시 누르면 첫 화면으로 돌아간다. 첫 화면에서는 세로 스크롤을 맨 위로 올린다. 이미 맨 위라면 동작하지 않는다.
- 영상에서 기본 재생 컨트롤을 숨기고 탭으로 중앙 재생·일시정지와 우하단 전체화면 버튼을 표시한다. 영상에서 아래로 밀면 PiP로 전환한다. PiP에는 좌상단 재생·일시정지와 우상단 닫기 버튼이 있다. 음악 독은 작은 크기에서도 기존 앨범 표지와 버튼 여백을 사용한다. 두 독의 자리 교대에는 280ms 슬라이드 전환을 사용한다.
- `./scripts/check-android.ps1`에서 포맷, 정적 분석, Flutter 테스트 18개와 서명된 Release APK `0.9.0+18`을 확인했다. 홈·검색 다음 페이지, 탭 재선택, 영상 화면의 재사용, 교대 애니메이션과 음악 독의 크기·간격을 테스트했다.
- Android 15 에뮬레이터에서 0.8.1 위에 설치했다. 실제 검색 카드, 조회수와 경과 시간, 검색 탭 재선택, 영상의 재생·일시정지와 전체화면 복귀를 확인했다. 아래로 밀어 PiP로 전환하고 PiP 버튼과 좌우 이동을 확인했다. 로그인 없이 홈을 열면 YouTube의 시청 안내가 표시됐다. 로그인 계정의 홈 피드와 Fold8 실기기 확인이 남았다.

## Android 0.8.1 수정

- Android 시작 화면에 Replica 포인트 색상 `#FF0035`를 적용했다.
- `./scripts/check-android.ps1`에서 정적 분석과 위젯 테스트 16개가 통과했다. 서명된 Release APK `0.8.1+17`을 Android 15 에뮬레이터의 0.8.0 위에 설치했다. 라이트와 다크 모드에서 시작 화면의 빨간 배경과 중앙 아이콘을 확인했다.

## 0.8.0 배포 결과

- [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.8.0)를 게시했다. 태그의 커밋은 `2da453b`이다.
- `Replica-0.8.0-release.apk`와 `.sha256`을 첨부했다. 게시 후 내려받은 APK의 SHA-256은 `9315af7fca428669101f1488c66dddf5453add93b639cc6aef2b104e17ca1aef`와 일치했다.
- Android 15 에뮬레이터에서 0.6.1의 새 버전 안내를 취소해 기존 앱이 유지되는 것을 확인했다. 다시 업데이트를 선택해 GitHub의 APK를 다운로드하고 `0.8.0+16`을 설치했다. 새 앱 설정에 최신 버전 안내가 표시됐다.

## Android 0.8.0 변경

- 음악 재생창과 영상 재생창을 별도로 유지한다. 영상의 앱 내 PiP와 큰 창은 같은 Android 영상 플레이어를 공유한다. 음악 독과 PiP를 함께 표시할 때는 좌우에 나누고 안쪽으로 스와이프하면 교대한다. 아래로 밀면 음악 독 또는 영상 PiP를 닫는다. 분할 화면에서는 최근 재생한 미디어를 큰 창에 두고 탐색 쪽의 독 또는 PiP로 교대한다.
- YMusicV4의 영상 상세, 채널 헤더, 구독, 평점, 댓글, 추천 영상 API를 연결했다. 공유는 Android 공유 창을 사용한다. 태그는 설명에 포함된 해시태그를 표시한다. 별도 태그 목록과 게시일의 상대 시간 변환은 이번 버전의 범위에서 제외했다. [릴리스 노트](releases/0.8.0.md)
- `./scripts/check-android.ps1`로 포맷, 정적 분석, 위젯 테스트 16개, 서명된 Release APK `0.8.0+16`을 확인했다. 위젯 테스트에서 영상 표면 유지, 양방향 독 교대, 작은 음악 독의 버튼 우선순위, 음악 기록 유지, 구독·평점 요청을 확인했다.
- Android 15 에뮬레이터(`webtube_test`)에서 Release APK를 0.7.0 위에 설치했다. 실제 공개 영상을 재생하고 채널 핸들, 통계, 댓글과 추천 영상을 확인했다. 커버 세로에서 PiP와 음악 독을 양방향으로 교대했다. 내부 가로에서 두 큰 창을 교대하는 동안 같은 영상 오디오 출력이 유지됐다. PiP를 아래로 밀자 영상 출력이 중단됐다. 음악 독을 위로 밀어 음악 재생창을 열고, 독을 아래로 닫은 뒤에도 같은 음악 오디오 출력이 유지됐다.
- Fold8 실기기와 로그인한 실제 계정의 구독·평점 확인이 남았다.

## Android 0.7.0 변경

- 설정, 보관함, 검색을 독립된 탭으로 유지한다. 탭은 눌렀을 때 즉시 전환한다. 고급 설정, 재생목록 더보기와 상세 화면은 현재 탭에 쌓이고 오른쪽에서 들어온다. 분할 화면에서는 탭 독의 좌우 스와이프로 음악 재생창과 탭 위치를 교대한다. 검색 영상은 별도 영상 재생창에서 연다.
- 보관함의 음악 재생목록에 **기록**, **저장된 곡**, 사용자 재생목록을 이 순서로 표시한다. 음악 기록은 곡 수 제한 없이 이 기기에 메타데이터를 저장한다. 업데이트 시 이 기기에 캐시한 현재 기기 기록, 이전 공용 기록 또는 동기화 대기곡을 로컬 기록으로 이전한다. 이전에 만든 원격 목록은 YouTube에서 확인할 수 있다. [릴리스 노트](releases/0.7.0.md)
- 다이얼로그의 기본 최소 높이는 180 dp, 최대 높이는 520 dp, 좌우 패딩은 18 dp다. 내용이 길면 스크롤한다. **설정 → 고급**에서 이 수치를 바꾼다. 폴더블에서는 분할 화면 가운데 여백도 조정한다. 저장 용량은 한 줄에서 입력하며 0은 제한 없음이다.
- `./scripts/check-android.ps1`로 포맷, 정적 분석, 위젯 테스트 16개, 서명된 Release APK `0.7.0+15`를 확인했다. `./gradlew.bat :replica-backend:test`에서 테스트 2개가 통과했다. `dist/Replica-0.7.0-release.apk`의 SHA-256은 `302e1d3225dbf09756863031dfba77ae5d4c46c8b197b8f6c3356a97bfc010cd`이다.
- Android 15 에뮬레이터(`webtube_test`)에서 0.6.1 위에 Release APK를 설치했다. 비행기 모드에서 기존 기록, 저장된 음원의 48 kHz 출력, 일시정지 후 출력 중단, 앱 재실행 후 기록 유지를 확인했다. 커버·내부 크기의 세로·가로 전환에서 오디오 세션이 유지됐다. 내부 가로에서 탭 독 스와이프로 위치를 바꿨다. 탭 복귀 시 상세 유지, 저장 용량 0, 다이얼로그 최대 높이 입력을 확인했다.
- 검색 결과를 눌러 독립된 영상 재생창을 열었다. 창을 닫은 뒤 검색 결과에 복귀했고 로컬 음악 기록의 곡 수가 유지됐다.
- Fold8 실기기에서 접기·펼치기 전후 재생 위치 유지와 가운데 여백 옵션의 표시를 확인하는 작업이 남았다. 위젯 테스트에서 네 가지 화면 크기와 가운데 여백 조정, 100곡을 넘는 기록의 이전을 확인했다.

## 0.6.1 배포 결과

- [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.6.1)를 게시했다. 태그의 커밋은 `7bdc3de`이다.
- `Replica-0.6.1-release.apk`와 `.sha256`을 첨부했다. 게시 후 내려받은 APK의 SHA-256은 `b19419c983746855edf195dbc2e058d3f7f2bb945ca5caafbb52c4bd4e1b1adb`와 일치했다.
- Android 15 에뮬레이터에서 0.6.0의 새 버전 안내와 **나중에** 선택 후 기존 버전 유지를 확인했다. 다시 업데이트를 선택해 `0.6.1+14`를 설치했다. 설정 화면에서 최신 버전 표시를 확인했다.

## Android 0.6.1 수정

- 더보기, 상세, 설정과 Android 창은 오른쪽에서 들어오고 뒤로 가면 오른쪽으로 나간다. 전체화면 음악 재생창은 아래에서 올라오고 닫을 때 아래로 내려간다.
- 순서 편집 독은 기본 탭 독과 같은 원형 버튼과 캡슐을 사용한다. 왼쪽에 전체 선택을 두고 캡슐의 같은 너비 두 칸에 추가와 삭제를 표시한다.
- `./scripts/check-android.ps1`로 Dart 포맷, 정적 분석, 위젯 테스트 16개, 서명된 Release APK `0.6.1+14`를 확인했다. 위젯 테스트에서 화면 전환 방향, 편집 독 크기, 선택 해제 후 버튼 비활성화를 확인했다.
- Android 15 에뮬레이터(`webtube_test`)에서 로그인 창의 전환 방향과 편집 독의 배치를 확인했다. 곡 순서를 변경하고 확정한 뒤 상세 화면에 반영된 것을 확인했다. Fold8 실기기 확인은 남아 있다.

## 0.6.0 배포 결과

- [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.6.0)를 게시했다. 태그의 커밋은 `459b288`이다.
- `Replica-0.6.0-release.apk`와 해당 `.sha256`을 첨부했다. 게시 후 내려받은 APK의 SHA-256은 `c80359b1b8e718dc275dd3f314bf842e38ae6604745d91b6863acc3ecdc5f956`과 일치했다.
- Android 15 에뮬레이터에서 설정의 업데이트 확인으로 0.5.2의 새 버전 안내와 **나중에** 선택 후 기존 버전 유지를 확인했다. 첫 설치 시도에서는 이전 앱이 임시 캐시에 저장해 APK 경로 검증에 실패했다. 이전 앱을 다시 실행해 앱 내 업데이트를 완료했다. 새 앱에 `0.6.0+13`이 설치됐고 설정에 최신 버전으로 표시됐다.
- 에뮬레이터의 내부 가로 크기에서 본문 스와이프로 재생창을 오른쪽으로 옮기고, 탭 독 스와이프로 재생창 위치를 유지하면서 검색 탭으로 이동했다.

## Android 0.6.0 변경

- 검색 결과의 재생을 YouTube 영상 스트리밍에 연결했다. 영상 아래에 제목, 채널명과 재생 화면의 동작을 표시한다. 검색 영상은 음악을 다운로드하거나 음악 기록에 추가하지 않는다.
- 보관함에 음악 기록과 음악 재생목록을 가로 카드로 표시한다. 이름 옆의 세로 점 버튼으로 항목 메뉴를 열고, **더보기**로 제목 중심의 세로 목록을 연다. 전체 목록과 상세 화면에 왼쪽에서 들어오는 화면 전환을 적용했다.
- 분할 화면 본문에서 좌우 위치를 교체한다. 단일·분할 화면 모두 하단 탭 독에서 탭을 전환한다.
- 음악 기록 동기화에서 곡을 옮길 때 바로 앞에 배치할 곡의 항목 ID를 전달하고 원격 반영을 재확인한다. 동기화 실패 문구의 한국어를 복구했다.
- `./scripts/check-android.ps1`로 Dart 포맷, 정적 분석, 위젯 테스트 16개, Release APK 서명과 버전 `0.6.0+13`을 확인했다. Android Gradle의 `:replica-backend:test`에서 재생목록 규칙 테스트 2개가 통과했다.
- Android 15 에뮬레이터(`webtube_test`)에서 0.5.2 위에 덮어 설치했다. Release APK에서 음악 재생목록의 더보기와 상세 화면 복귀, 검색 영상의 화면과 48kHz 오디오 출력을 확인했다. 영상 화면을 닫은 뒤 오디오가 중단되고 검색 결과가 다시 표시됐다. 저장된 곡은 0곡이었다. Fold8 실기기와 실제 YouTube 계정에서 원격 음악 기록 동기화 검증이 남아 있다.

## Android 0.5.4 수정

- 분할 화면에서 저장된 위치가 없으면 재생창을 왼쪽에 표시한다. 좌우 전환 제스처와 위치 저장을 지원한다.
- `./scripts/check-android.ps1`로 Dart 포맷, 정적 분석, 위젯 테스트 15개를 확인했다. `dist/Replica-0.5.4-release.apk`의 배포 서명, 패키지 ID, 버전 `0.5.4+12`, SHA-256을 검증했다.
- Android 15 에뮬레이터(`webtube_test`)에서 Release APK를 실행했다. 내부 가로 크기에서 왼쪽 기본 배치, 양쪽 제스처로 위치 전환, 앱을 다시 열었을 때 오른쪽 선택 복원, 세로에서 가로로 돌아왔을 때 왼쪽 배치 복원을 확인했다. 커버 세로·가로 크기에서는 보관함이 화면 전체 너비를 사용하는 것을 확인했다.
- Fold8 실기기에서 커버·내부 화면의 회전과 접기·펼치기 전후 배치 및 재생 상태 확인이 남아 있다.

## Android 0.5.3 수정

- 곡 선택 모드의 **전체 선택** 버튼을 상단에서 하단 독 좌측(기존 설정 버튼 자리)으로 옮기고 같은 크기(62×62 원형)로 맞췄다.
- 전체 선택 원형 버튼의 아이콘 아래에 `전체` 문구를 표시한다.
- `./scripts/check-android.ps1` 통과. Dart 포맷, 정적 분석, 위젯 테스트 15개(하단 좌측 62×62 원형 전체 선택 버튼과 `전체` 문구·상태 전환 확인 포함), Release APK(24.5MB) 서명 및 버전 `0.5.3+11`을 확인했다.
- Fold8 실기기와 에뮬레이터 화면 확인은 미검증이다. GitHub Release 게시 전 상태이며 `dist/Replica-0.5.3-release.apk`에 빌드 산출물을 생성했다.

## 0.5.2 배포 결과

- [GitHub 최신 릴리스](https://github.com/tyt0815/Replica/releases/tag/v0.5.2)를 게시했다. 태그 커밋은 `e34b2d5`이다.
- `Replica-0.5.2-release.apk`(24.5MB)와 `Replica-0.5.2-release.apk.sha256`을 첨부했다. 게시 전후 내려받은 APK의 SHA-256이 `e91c6f79af73097a2f3d6db14c21497b063f1a3553166846e7d7851064b2e8ca`로 일치했다.

## Android 0.5.2 수정

- 곡 선택 모드 상단 좌측의 **전체 선택** 버튼을 우측 확정 버튼과 같은 42×42 원형 버튼(`_DockCircleButton`)으로 변경했다.
- 선택 모드 하단 독의 **삭제** 버튼 옆에 **재생목록에 추가** 버튼을 추가했다. 선택한 여러 곡을 한 번에 기존 재생목록이나 새 재생목록에 추가하고 원격 동기화를 수행한다.
- `./scripts/check-android.ps1` 통과. 정적 분석, 위젯 테스트 15개(원형 전체 선택 버튼 크기·상태 전환 및 재생목록에 추가 버튼 확인 포함), Release APK(24.5MB) 서명 및 버전 `0.5.2+10`을 확인했다.

## 0.5.1 배포 결과

- [GitHub 최신 릴리스](https://github.com/tyt0815/Replica/releases/tag/v0.5.1)를 게시했다. 태그 커밋은 `196a888`이다.
- `Replica-0.5.1-release.apk`(24.5MB)와 `Replica-0.5.1-release.apk.sha256`을 첨부했다. 게시 전후 내려받은 APK의 SHA-256이 `64ee7109f5097f2923885a98db09ad3071c85e8c256a9b09ad911d5643a44402`로 일치했다.

## Android 0.5.1 수정

- `ymusic-io/ffmpeg-build`(`n9.1-dev-18-g90cca8111b`)의 사전 빌드 Android `libffmpeg.so`(arm64-v8a·x86_64)를 체크섬 검증 후 스테이징하도록 `scripts/check-android.ps1`을 보완했다. `ReplicaBackend`가 `vendor/YMusicV4`의 `Ffmpeg.toOpus` / `Ffmpeg.toM4a`를 호출해 Opus 선택 시 `.opus`(Ogg Opus), M4A 선택 시 커버 아트·메타데이터 포함 `.m4a`로 저장한다.
- 화면 상단의 뒤로 버튼을 제거했다. Android 뒤로 가기로 화면과 곡 선택을 닫는다. 곡을 길게 누르면 해당 곡을 선택한다. 기존 뒤로 버튼 위치의 원형 버튼은 모든 곡이 선택됐을 때 체크를 표시한다.
- 더보기의 편집은 상세 화면 위에 재생목록 설정 다이얼로그를 연다. 이름과 자동 다운로드를 저장한다. 저장된 곡과 재생 기록은 시스템 목록이므로 이름을 고정한다.
- 자동 다운로드는 안 함, Wi-Fi에서만, 항상 중 목록별로 설정한다. 기존 0.5.0에서 켠 목록은 항상으로 읽는다. 안 함이 기본이다. Wi-Fi 모드는 개별 다운로드 시작 전에 활성 연결을 확인한다.
- ./scripts/check-android.ps1 통과. 정적 분석, 위젯 테스트 15개, Release APK(24.5MB) 서명과 버전 0.5.1+9를 확인했다. 위젯 테스트에서 다이얼로그 저장·취소, 이름 변경, Wi-Fi 유무와 새 곡 다운로드를 검증했다.
- Android 에뮬레이터(`webtube_test`)에서 0.5.1 Release APK 설치 후 `10 Second Piano Piece 1.opus` 변환 다운로드(8초)와 자동 재생(`USAGE_MEDIA` / `CONTENT_TYPE_MUSIC`, `state:started`, 48kHz)을 확인했다. 다이얼로그의 세 옵션, 길게 누른 곡 선택, 전체 선택, 가로 회전 후 선택 유지도 확인했다. Fold8 실기기와 실제 YouTube 자동 다운로드는 미검증이다.

## Android 0.5.0 수정

- 편집 중에도 재생목록 상세 화면의 커버, 제목, 곡 목록을 유지한다. 각 행의 왼쪽에서 곡을 선택하고 일반 재생목록의 오른쪽 손잡이로 순서를 바꾼다. 하단 독은 슬라이드 전환한다.
- 일반 YouTube 재생목록의 편집 화면에 동기화 시 자동 다운로드 체크박스를 표시한다. 기본값은 꺼짐이다. 확정한 목록별 설정은 기기에 보관하고, 동기화 후 누락된 파일만 요청한다. 기존 설정 파일은 자동으로 꺼짐으로 해석한다.
- ./scripts/check-android.ps1 통과. 정적 분석, 위젯 테스트 15개, Release APK 서명과 버전 0.5.0+8을 확인했다. 위젯 테스트에서 기본값, 편집 취소, 확정, 새로고침 뒤 새 곡만 다운로드를 검증했다.
- Android 에뮬레이터에서 0.4.3 위에 설치했다. 저장된 곡 편집의 제목과 독을 확인했다. 세로에서 전체 선택 후 가로로 회전해 선택 유지도 확인했다. Fold8 실기기와 실제 YouTube 자동 다운로드는 미검증이다.

## 0.4.3 배포 결과

- [GitHub 최신 릴리스](https://github.com/tyt0815/Replica/releases/tag/v0.4.3)를 게시했다. 태그 커밋은 cac1138이다.
- Replica-0.4.3-release.apk와 체크섬을 첨부했다. 게시 전후 내려받은 APK의 SHA-256이 48eee754eb9b913b3b2da8b21223fa3a6f795a6102c7c6548269b13b2c052b82 로 일치했다.

## Android 0.4.3 수정

- 현재 오디오를 먼저 정지한다. 저장된 곡은 바로 준비하고, 미저장 곡은 다운로드 완료 응답으로 받은 파일 경로를 재생기에 전달한다.
- Android Media3 폴백과 Flutter가 중복 요청하던 오디오 포커스를 Flutter에서 관리한다. Android 브리지는 준비가 완료될 때 파일 로드 응답을 보낸다.
- 재생목록과 저장된 곡 편집에서 원형 선택 표시와 전체 선택·삭제 독을 사용한다. 상단 체크로 변경을 저장한다. 일반 재생목록은 드래그로 순서를 변경한다. 동기화 성공·대기 알림을 제거했다.
- ./scripts/check-android.ps1 통과. 정적 분석, 위젯 테스트 14개, Release APK 서명과 버전 0.4.3+7을 확인했다.
- Android 에뮬레이터 Release APK에서 0.4.2 위 설치, 저장곡 첫 탭의 48kHz 오디오 출력, 곡 전환, 일시정지, 확정 뒤 선택 파일 삭제를 확인했다.
- 다음 확인은 실제 YouTube 미저장 곡 재생과 Fold8 커버·내부의 세로·가로 전환이다.

## 0.4.2 배포 결과

- [GitHub 최신 릴리스](https://github.com/tyt0815/Replica/releases/tag/v0.4.2) 게시 확인. 태그 커밋은 64474d8이다.
- Replica-0.4.2-release.apk와 Replica-0.4.2-release.apk.sha256을 첨부했다. 게시 전후 내려받은 APK의 SHA-256은 f77bd65f1d0c639f3d53fee7d077189610e23c26e3f4447321f3c1a0772817fa 로 일치했다.

## Android 0.4.2 수정

- YMusic의 yplrm1 토큰에서 곡 항목 ID를 추출하도록 수정했다. 곡 이동과 앞 곡 지정에 같은 규칙을 사용한다.
- 목록 생성·조회·이름 변경의 Android 응답과 요청을 Flutter 규격에 맞췄다. 기기별 목록이 없고 History.rm이 있으면 하나를 History.기기이름.rm으로 변경한다. 기존 중복 목록은 보존한다. 새 목록은 첫 곡 기록 전에 ID를 저장한다.
- 최근 재생한 곡을 원격 기록 목록 맨 앞으로 이동하고 최대 100곡을 유지한다.
- ./scripts/check-android.ps1 통과. 정적 분석, 위젯 테스트 14개, 서명된 Release APK 0.4.2+6 검증 완료. 기존 History 이름 변경 후 세 번의 재생 요청이 같은 ID를 쓰는지 검사했다. Gradle :replica-backend:test에서 엔진 토큰 회귀 테스트 통과.
- Android 에뮬레이터에서 0.4.1 위에 0.4.2 설치 및 실행을 확인했다. 다음 확인은 실제 YouTube 계정에서 목록 순서를 바꾸고 다른 클라이언트에서 다시 읽는 것과 Fold8 실기기 확인이다.

## 0.4.1 배포 결과

- 최신 [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.4.1) 게시 완료. 태그 커밋은 79bce59다.
- Replica-0.4.1-release.apk와 해당 .sha256 파일을 게시했다. 게시 전후 내려받은 APK의 SHA-256은 8d67290b7e594261617dd39b65adea78e32977e2302eea7b8be883a82852504a로 일치했다.
- 읽기 전용 Android 에뮬레이터에서 배포 APK 0.4.0 설치 후 0.4.1 덮어쓰기에 성공했다. 패키지 버전과 업데이트 후 앱 시작을 확인했다. Fold8 실기기와 실제 계정의 재생목록 동기화는 미검증이다.

## Android 0.4.1 수정

- 재생목록 편집 시 YouTube 항목 ID로 곡을 이동한다. 원격 순서를 확인한 뒤 버전이 포함된 목록 이름을 반영한다.
- Android 기본·원형 런처 아이콘 XML 네 개를 ReplicaTube 원본과 해시로 대조했다. 배경은 #FF0035다.
- ./scripts/check-android.ps1 통과. 정적 분석과 위젯 테스트 14개, Release APK 서명 및 버전 0.4.1+5를 확인했다.
- 연결된 Android 기기가 없어 실제 계정의 재생목록 순서와 Fold8 런처 표시는 미검증이다. 다음 확인은 곡 이동 후 다른 기기에서 같은 목록을 다시 여는 것이다.

## Android 시험판 0.4.0

`crates/replica-music-core` Rust 코드와 Flutter 내부 네트워크·재생 코드(`HttpClient`, `just_audio`, `ffi`)를 모두 제거했다. Flutter(`apps/replica/lib`)는 UI와 `MethodChannel` 브리지만 담당한다.

- **공통 Kotlin 백엔드 (`apps/replica/android/replica-backend`)**: `vendor/YMusicV4`를 수정 없이 Gradle `includeBuild`로 연결했다.
  - 검색(`yt/search`), 계정 정보(`yt/account`), 보관함·재생목록 조회(`yt/library`, `yt/playlist`), 곡 추가·제거(`yt/playlist/add`, `yt/playlist/remove`), SABR 오디오 다운로드(`DynamicEnginePlayer` + `SabrSpecBuilder` + `SabrSession`), 썸네일 로딩(`KmpHttpClient`)은 모두 `vendor/YMusicV4` 모듈을 사용한다.
  - `vendor/YMusicV4`에 없는 빈 `.rm` 목록 생성, 목록 이름 변경·삭제, 곡 순서 동기화, 기기별 재생 기록, GitHub Releases 앱 업데이트(`tyt0815/Replica`), 오류 로그 저장은 상위 저장소의 순수 Kotlin 백엔드에서 YMusic의 `:kmpHttp:core`와 공유 쿠키를 재사용해 보완했다.
- **Android 어댑터 (`apps/replica/android/app`)**: `WebViewCookieJar`, `YMusicPlayerBridge`(`LocalPlayer` 우선, `ffmpeg-build` 부재 시 Media3 `ExoPlayer` 폴백), `AppUpdatePlugin`, `WebLoginActivity`, `proguard-rules.pro`(QuickJS/MSE JNI keep)를 연결했다.

## 확인한 동작

- `0.4.0` 커밋 `6078b51`에 태그 `v0.4.0`을 붙여 [v0.4.0 릴리스](https://github.com/tyt0815/Replica/releases/tag/v0.4.0)를 게시했다.
- 첨부 파일은 `Replica-0.4.0-release.apk`(19.9MB)와 `Replica-0.4.0-release.apk.sha256`이다. `./scripts/release-android.ps1`로 게시 전후 내려받은 APK의 SHA-256(`fadf9064e994f299173655bd81f928094f7ca989b5dbe4e45094ea13f3eead10`) 일치를 확인했다.
- `git submodule status --recursive`: `vendor/YMusicV4` 변경 없음 확인.
- `./scripts/check-android.ps1`: `flutter pub get`, `dart format`(0 changed), `flutter analyze`(이슈 없음), 위젯 테스트 14개 통과, Release APK(`dist/Replica-0.4.0-release.apk`, 19.9MB) 빌드 및 배포 인증서 지문(`4b61423c...`)·패키지 ID(`io.replicamedia.replica`)·버전(`0.4.0+4`) 검증 완료.
- Android 15 x86_64 에뮬레이터(`emulator-5580`) 검증:
  - 기존 `0.3.0`(`versionCode=3`) 위에 `0.4.0`(`versionCode=4`) Release APK 덮어쓰기 설치 성공.
  - `vendor/YMusicV4` QuickJS `DynamicEngineManager`를 통한 `10 second piano` 검색 결과 정상 표시.
  - `vendor/YMusicV4` `DynamicEnginePlayer` + `SabrSession`을 통한 `10 Second Piano Piece 1.webm` 다운로드(8초) 완료.
  - 미니 플레이어 재생 시 `USAGE_MEDIA` / `CONTENT_TYPE_MUSIC` 오디오 출력(`state:started`, 48kHz)과 일시정지 시 출력 중단 확인.

## 미해결 항목

- ARM64 실기기 검증은 남아 있다.
- Fold8 커버·내부 화면의 세로·가로 회전과 접기·펼치기 실기기 검증은 남아 있다(위젯 테스트로 4가지 화면 상태 레이아웃은 검증됨).
- `ffmpeg-build`가 로컬에 없어 MSE 스트리밍 플레이어와 `AudioFxNative`는 비활성 상태이며, 로컬 재생은 Media3 `ExoPlayer` 폴백으로 동작한다.

## 다음 시작점

영상 재생 화면과 FFmpeg/MSE 스트리밍 연결, 엔진 JS OTA 수신·복구 검증, Windows 데스크톱 사이드카/JNI 연결을 진행한다.

## 배포 인계

Replica Music의 작업 지침, README, 환경·검증·빌드 스크립트와 게시된 v0.16.1을 대조했다. Replica는 기존 빌드 스크립트의 APK별 `.sha256` 이름을 사용한다. [참고 릴리스](https://github.com/tyt0815/ReplicaMusic/releases/tag/v0.16.1)

Replica 0.1.0은 디버그 키로 서명한 로컬 시험판이다. 0.2.0부터 전용 배포 인증서를 사용한다. 공개 저장소의 최신 릴리스를 설정 화면에서 확인한다. APK 크기와 GitHub가 제공한 SHA-256을 대조한 뒤 시스템 설치 화면을 연다. 배포 시 [릴리스 작업](../AGENTS.md#릴리스-작업)을 따른다.
